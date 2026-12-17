-- Persist the Google signed-in user in public.profiles (in addition to
-- auth.users.user_metadata). Safe to run multiple times.
alter table public.profiles add column if not exists email text;
alter table public.profiles add column if not exists auth_provider text;
alter table public.profiles add column if not exists firebase_uid text;

-- Backfill profiles created before these columns existed.
update public.profiles p
   set email = u.email
  from auth.users u
 where p.id = u.id
   and (p.email is null or p.email = '');

update public.profiles p
   set auth_provider = 'google',
       firebase_uid = u.user_metadata->>'firebase_uid'
  from auth.users u
 where p.id = u.id
   and u.user_metadata->>'auth_provider' = 'google'
   and (p.auth_provider is null or p.auth_provider = '');
