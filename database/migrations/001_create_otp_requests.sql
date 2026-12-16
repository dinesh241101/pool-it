-- Creates the otp_requests table required by the backend OTP auth flow.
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
