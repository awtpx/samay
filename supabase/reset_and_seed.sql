-- Reset ALL application & user data in Supabase and recreate the clean Admin account
-- Set session setting before running if you want a known bootstrap password:
--   select set_config('app.bootstrap_admin_password', '<strong-password>', true);
-- Otherwise a cryptographically random password is generated (reset via Supabase Dashboard).

begin;

do $$
declare
  tbl text;
begin
  foreach tbl in array array[
    'public.deadline_completions',
    'public.deadlines',
    'public.assets',
    'public.room_subjects',
    'public.app_updates',
    'public.profiles',
    'public.class_rooms'
  ]
  loop
    if to_regclass(tbl) is not null then
      execute format('delete from %s', tbl);
    end if;
  end loop;
end;
$$;
delete from auth.users;

-- Create clean starter room so Admin & new registrations work immediately
with starter_room as (
  insert into public.class_rooms (room_name, semester_badge, secret_code)
  values ('Class Room 1', 'SEMESTER III • B.TECH CSE', 'CSE-SEM3-2026')
  returning id, secret_code, semester_badge
),
new_admin as (
  select gen_random_uuid() as uid
),
inserted_user as (
  insert into auth.users (
    instance_id,
    id,
    aud,
    role,
    email,
    encrypted_password,
    email_confirmed_at,
    confirmation_token,
    recovery_token,
    email_change_token_new,
    email_change,
    raw_app_meta_data,
    raw_user_meta_data,
    created_at,
    updated_at
  )
  select
    '00000000-0000-0000-0000-000000000000',
    na.uid,
    'authenticated',
    'authenticated',
    'maxpain@academicshub.com',
    extensions.crypt(
      coalesce(
        nullif(current_setting('app.bootstrap_admin_password', true), ''),
        encode(extensions.gen_random_bytes(24), 'hex')
      ),
      extensions.gen_salt('bf')
    ),
    now(),
    '',
    '',
    '',
    '',
    '{"provider":"email","providers":["email"]}'::jsonb,
    jsonb_build_object(
      'full_name', 'maxpain',
      'roll_number', 'ADMIN-01',
      'role', 'admin',
      'room_code', sr.secret_code,
      'room_id', sr.id::text
    ),
    now(),
    now()
  from new_admin na
  cross join starter_room sr
  returning id
),
inserted_identity as (
  insert into auth.identities (
    id,
    user_id,
    identity_data,
    provider,
    provider_id,
    last_sign_in_at,
    created_at,
    updated_at
  )
  select
    gen_random_uuid(),
    iu.id,
    jsonb_build_object(
      'sub', iu.id::text,
      'email', 'maxpain@academicshub.com',
      'email_verified', true,
      'phone_verified', false
    ),
    'email',
    iu.id::text,
    now(),
    now(),
    now()
  from inserted_user iu
  returning user_id
)
insert into public.profiles (
  id,
  email,
  full_name,
  roll_number,
  role,
  room_id,
  room_code,
  semester_badge
)
select
  ii.user_id,
  'maxpain@academicshub.com',
  'maxpain',
  'ADMIN-01',
  'admin',
  sr.id,
  sr.secret_code,
  sr.semester_badge
from inserted_identity ii
cross join starter_room sr
on conflict (id) do update
  set role = 'admin',
      full_name = 'maxpain',
      roll_number = 'ADMIN-01',
      room_id = excluded.room_id,
      room_code = excluded.room_code,
      semester_badge = excluded.semester_badge;

commit;
