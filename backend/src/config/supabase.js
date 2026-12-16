const { createClient } = require('@supabase/supabase-js');

const supabaseUrl = (process.env.SUPABASE_URL || '').trim();
const supabaseServiceKey = (
  process.env.SUPABASE_SERVICE_ROLE_KEY || process.env.SUPABASE_SECRET_KEY || ''
).trim();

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
