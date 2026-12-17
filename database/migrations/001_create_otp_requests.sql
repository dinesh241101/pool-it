-- Creates/upgrades the otp_requests table used by the backend OTP auth flow.
-- `code` stores the plain 6-digit OTP (e.g. 123456); `code_hash` keeps the
-- SHA-256 copy for backward compatibility with older verification logic.
-- Safe to run multiple times.
create table if not exists public.otp_requests (
  phone        text primary key,
  code         text,
  code_hash    text,
  expires_at   timestamptz not null,
  attempts     integer not null default 0,
  last_sent_at timestamptz not null default now(),
  updated_at   timestamptz not null default now()
);

-- Upgrade an existing table to the current shape.
alter table public.otp_requests add column if not exists code text;
alter table public.otp_requests add column if not exists code_hash text;
alter table public.otp_requests alter column code_hash drop not null;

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
-- policies are required; see poolit_schema.sql for the revokes.
