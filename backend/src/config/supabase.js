const { createClient } = require('@supabase/supabase-js');

const supabaseUrl = (process.env.SUPABASE_URL || '').trim();
const supabaseServiceKey = (
  process.env.SUPABASE_SERVICE_ROLE_KEY || process.env.SUPABASE_SECRET_KEY || ''
).trim();-- Creates the otp_requests table required by the backend OTP auth flow.
-- Safe to run multiple times.
create table if not exists public.otp_requests (
  phone        text primary key,
  code_hash    text not null,
  expires_at   timestamptz not null,
  attempts     integer not null default 0,
  last_sent_at timestamptz not null default now(),
  updated_at   timestamptz not null default now()
);

-- Add `code` column for compatibility with backends that store the hash in `code`.
alter table public.otp_requests add column if not exists code text;

-- Keep updated_at fresh.
create or replace function public.set_updated_at()
returns trigger language plpgsql
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

drop trigger if exists otp_requests_updated_at on public.otp_requests;
create trigger otp_requests_updated_at
  before update on public.otp_requests
  for each row execute function public.set_updated_at();

-- The backend uses the service role key (bypasses RLS). No anon/authenticated
-- policies are required.


const hasSupabaseCredentials = Boolean(supabaseUrl && supabaseServiceKey);
const hasValidSupabaseUrl = /^https?:\/\//i.test(supabaseUrl);

if (!hasSupabaseCredentials || !hasValidSupabaseUrl) {
  console.warn(
    'Supabase credentials not set or SUPABASE_URL is invalid. Admin client unavailable.'
  );
}

const supabaseAdmin = createClient(
  hasValidSupabaseUrl ? supabaseUrl : 'http://localhost',
  supabaseServiceKey || 'missing-service-key',
  {
    auth: {
      autoRefreshToken: false,
      persistSession: false,
    },
  }
);

function isSupabaseConfigured() {
  return hasSupabaseCredentials && hasValidSupabaseUrl;
}

// Turns a Supabase/network error into a short, safe reason we can return to
// the client and log. Never includes credentials.
function classifySupabaseError(err) {
  const message = String(err?.message || err?.error_description || err || '');
  const code = String(err?.code || '').toLowerCase();
  const lower = message.toLowerCase();

  if (
    code === 'enotfound' ||
    code === 'econnrefused' ||
    code === 'etimedout' ||
    lower.includes('fetch failed') ||
    lower.includes('network') ||
    lower.includes('getaddrinfo')
  ) {
    return 'supabase_unreachable';
  }
  if (err?.status === 401 || lower.includes('invalid api key') || lower.includes('jwt')) {
    return 'supabase_auth_failed';
  }
  // Missing column (PostgREST schema cache) is different from missing table.
  if (lower.includes('schema cache') && lower.includes('column')) {
    return 'supabase_column_missing';
  }
  if (lower.includes('could not find the table')) {
    return 'supabase_table_missing';
  }
  if (lower.includes('schema cache') && lower.includes('table')) {
    return 'supabase_table_missing';
  }
  if (lower.includes('relation') && lower.includes('does not exist')) {
    return 'supabase_table_missing';
  }
  return 'supabase_error';
}

// Deep health check: verifies the configured project + secret key actually
// work by making one lightweight admin request. Bounded by a timeout so a
// hanging Supabase project can never hang the health endpoint.
async function checkSupabase(timeoutMs = 5000) {
  if (!isSupabaseConfigured()) {
    return {
      ok: false,
      reason: 'supabase_not_configured',
      error: 'SUPABASE_URL and a secret/service key must be set',
    };
  }

  let timer;
  try {
    const request = supabaseAdmin.auth.admin.listUsers({ page: 1, perPage: 1 });
    const timeout = new Promise((_, reject) => {
      timer = setTimeout(() => reject(new Error('Supabase health check timed out')), timeoutMs);
    });
    const { error } = await Promise.race([request, timeout]);
    if (error) {
      return { ok: false, reason: classifySupabaseError(error), error: error.message };
    }
    return { ok: true, reason: 'ok' };
  } catch (err) {
    return { ok: false, reason: classifySupabaseError(err), error: err.message };
  } finally {
    if (timer) clearTimeout(timer);
  }
}

module.exports = {
  supabaseAdmin,
  isSupabaseConfigured,
  classifySupabaseError,
  checkSupabase,
};
