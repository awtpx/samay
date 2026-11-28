-- AcademicHub Production Schema (PostgreSQL + Room Access + Zero-Email Auth RPC + Admin RLS + Storage + Realtime)
-- Run this complete script once in your Supabase Dashboard -> SQL Editor.
-- Safe to re-run multiple times (fully idempotent).

create extension if not exists pgcrypto with schema extensions;

-- 0. Class Rooms Table (Identified by Secret Room Code)
create table if not exists public.class_rooms (
  id uuid primary key default gen_random_uuid(),
  room_name text not null,
  semester_badge text not null default 'SEMESTER III • B.TECH CSE',
  secret_code text not null unique,
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now()
);

create index if not exists idx_class_rooms_secret_code_upper
  on public.class_rooms (upper(trim(secret_code)));

-- Seed default secret room code so new users can register right away
insert into public.class_rooms (room_name, semester_badge, secret_code)
values ('B.Tech CSE • Section A', 'SEMESTER III • B.TECH CSE', 'CSE-SEM3-2026')
on conflict (secret_code) do nothing;

-- Public-safe RPC to verify a secret room code BEFORE account creation
create or replace function public.verify_room_code(code_input text)
returns table (
  id uuid,
  room_name text,
  semester_badge text,
  secret_code text
)
language sql
security definer
set search_path = ''
as $$
  select r.id, r.room_name, r.semester_badge, r.secret_code
  from public.class_rooms r
  where upper(trim(r.secret_code)) = upper(trim(code_input))
  limit 1;
$$;

grant execute on function public.verify_room_code(text) to anon, authenticated;

-- Keep denormalized profiles.room_code and profiles.semester_badge synced whenever class_rooms changes
create or replace function public.sync_profiles_on_room_update()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.secret_code is distinct from old.secret_code
     or new.semester_badge is distinct from old.semester_badge then
    update public.profiles
    set
      room_code = new.secret_code,
      semester_badge = coalesce(new.semester_badge, semester_badge)
    where room_id = new.id;
  end if;
  return new;
end;
$$;

drop trigger if exists on_class_room_updated_sync_profiles on public.class_rooms;
create trigger on_class_room_updated_sync_profiles
  after update of secret_code, semester_badge on public.class_rooms
  for each row execute procedure public.sync_profiles_on_room_update();

-- 1. Profiles Table (extends auth.users)
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text not null default 'Student User',
  roll_number text not null default '23CSE0000',
  program text not null default 'B.Tech Computer Science & Engg.',
  semester_badge text not null default 'SEMESTER III • B.TECH CSE',
  batch text not null default 'Batch B2 • Section A',
  email text not null,
  role text not null default 'student' check (role in ('student', 'cr_faculty', 'admin')),
  room_id uuid references public.class_rooms(id) on delete set null,
  room_code text,
  cgpa text not null default '9.00',
  course_alerts jsonb not null default '{"CS301": true, "CS304": true, "CS302": true, "MA301": true}'::jsonb,
  reminder_prefs jsonb not null default '{"before24h": true, "before2h": true, "instantAssetAlerts": true}'::jsonb,
  created_at timestamptz not null default now()
);

create index if not exists idx_profiles_room_id on public.profiles (room_id);
create index if not exists idx_profiles_role on public.profiles (role);

-- Helper to check if current auth user is an admin without RLS recursion
create or replace function public.is_admin()
returns boolean
language sql
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.profiles
    where id = auth.uid() and role = 'admin'
  );
$$;

-- Automatically create a profile row when a user is created and bind them to the verified room
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer set search_path = ''
as $$
declare
  matched_room public.class_rooms%rowtype;
  requested_code text;
  requested_role text;
  default_course_alerts jsonb;
begin
  requested_code := upper(trim(coalesce(new.raw_user_meta_data ->> 'room_code', '')));
  if requested_code <> '' then
    select * into matched_room
    from public.class_rooms
    where upper(trim(secret_code)) = requested_code
    limit 1;
  end if;

  -- Public registration defaults to student (bootstrap admin for maxpain@academicshub.com)
  requested_role := case
    when lower(coalesce(new.email, '')) = 'maxpain@academicshub.com'
      and not exists (select 1 from public.profiles where role = 'admin') then 'admin'
    else 'student'
  end;

  select coalesce(
    jsonb_object_agg(rs.course_code, true),
    '{"CS301": true, "CS304": true, "CS302": true, "MA301": true}'::jsonb
  )
  into default_course_alerts
  from public.room_subjects rs
  where requested_role = 'admin'
     or matched_room.id is null
     or rs.room_id is null
     or rs.room_id = matched_room.id;

  insert into public.profiles (
    id, email, full_name, roll_number, role, room_id, room_code, semester_badge, course_alerts
  )
  values (
    new.id,
    coalesce(new.email, ''),
    coalesce(new.raw_user_meta_data ->> 'full_name', split_part(coalesce(new.email, 'student'), '@', 1)),
    coalesce(new.raw_user_meta_data ->> 'roll_number', '23CSE1042'),
    requested_role,
    matched_room.id,
    matched_room.secret_code,
    coalesce(matched_room.semester_badge, 'SEMESTER III • B.TECH CSE'),
    default_course_alerts
  )
  on conflict (id) do nothing;

  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute procedure public.handle_new_user();

-- Prevent non-admin users from escalating privileges or reassigning restricted profile fields
create or replace function public.prevent_non_admin_profile_privilege_change()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if auth.uid() is not null and not public.is_admin() then
    if new.role is distinct from old.role
       or new.room_id is distinct from old.room_id
       or new.room_code is distinct from old.room_code
       or new.email is distinct from old.email
       or new.id is distinct from old.id then
      raise exception 'Insufficient privileges to modify restricted profile fields.';
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists on_profile_before_update_prevent_privilege_change on public.profiles;
create trigger on_profile_before_update_prevent_privilege_change
  before update on public.profiles
  for each row execute procedure public.prevent_non_admin_profile_privilege_change();

-- Zero-email student registration RPC (avoids Supabase Auth SMTP "email rate limit exceeded")
create or replace function public.register_with_room_code(
  room_code_input text,
  email_input text,
  password_input text,
  full_name_input text,
  roll_number_input text default '23CSE1042'
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  matched_room public.class_rooms%rowtype;
  clean_email text;
  clean_name text;
  clean_roll text;
  new_uid uuid;
begin
  clean_email := lower(trim(coalesce(email_input, '')));
  clean_name := upper(trim(coalesce(full_name_input, '')));
  clean_roll := coalesce(nullif(trim(coalesce(roll_number_input, '')), ''), '23CSE1042');

  if clean_email = '' or position('@' in clean_email) = 0 then
    raise exception 'Enter a valid university email address.';
  end if;
  if length(coalesce(password_input, '')) < 6 then
    raise exception 'Password must be at least 6 characters long.';
  end if;
  if clean_name = '' then
    raise exception 'Full name is required.';
  end if;

  select * into matched_room
  from public.class_rooms
  where upper(trim(secret_code)) = upper(trim(coalesce(room_code_input, '')))
  limit 1;

  if matched_room.id is null then
    raise exception 'Invalid secret room code. Ask your Admin for the active class room ID.';
  end if;

  if exists (
    select 1 from auth.users where lower(coalesce(email, '')) = clean_email
  ) then
    raise exception 'An account with this email is already registered.';
  end if;

  new_uid := gen_random_uuid();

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
  values (
    '00000000-0000-0000-0000-000000000000',
    new_uid,
    'authenticated',
    'authenticated',
    clean_email,
    extensions.crypt(password_input, extensions.gen_salt('bf')),
    now(),
    '',
    '',
    '',
    '',
    '{"provider":"email","providers":["email"]}'::jsonb,
    jsonb_build_object(
      'full_name', clean_name,
      'roll_number', clean_roll,
      'role', 'student',
      'room_code', matched_room.secret_code,
      'room_id', matched_room.id::text
    ),
    now(),
    now()
  );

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
  values (
    gen_random_uuid(),
    new_uid,
    jsonb_build_object(
      'sub', new_uid::text,
      'email', clean_email,
      'email_verified', true,
      'phone_verified', false
    ),
    'email',
    new_uid::text,
    now(),
    now(),
    now()
  );

  return new_uid;
end;
$$;

grant execute on function public.register_with_room_code(text, text, text, text, text) to anon, authenticated;

-- 2. Deadlines Table (scoped to class_rooms)
create table if not exists public.deadlines (
  id uuid primary key default gen_random_uuid(),
  room_id uuid references public.class_rooms(id) on delete cascade,
  title text not null,
  subject text not null,
  course_code text not null,
  task_type text not null check (task_type in ('Assignment', 'Lab', 'Exam', 'Quiz')),
  due_at timestamptz not null,
  posted_by text not null default 'Faculty' check (posted_by in ('Faculty', 'CR')),
  description text not null default '',
  submission_mode text not null default 'LMS Portal Upload',
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now()
);

create index if not exists idx_deadlines_room_due on public.deadlines (room_id, due_at);

-- 3. Per-Student Deadline Completions
create table if not exists public.deadline_completions (
  deadline_id uuid not null references public.deadlines(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  completed_at timestamptz not null default now(),
  primary key (deadline_id, user_id)
);

-- 4. Academic Assets Table (scoped to class_rooms)
create table if not exists public.assets (
  id uuid primary key default gen_random_uuid(),
  room_id uuid references public.class_rooms(id) on delete cascade,
  title text not null,
  subject text not null,
  course_code text not null,
  category text not null check (category in ('Lecture Notes', 'Lab Manuals', 'PYQs', 'Assignments')),
  file_type text not null check (file_type in ('PDF', 'ZIP', 'DOCX', 'PPT', 'VIDEO', 'IMAGE', 'FILE')),
  uploader_role text not null default 'Faculty' check (uploader_role in ('Faculty', 'CR')),
  uploader_name text not null default 'Faculty Desk',
  size_label text not null default '1.0 MB',
  size_mb numeric not null default 1.0,
  storage_path text,
  file_url text,
  summary text not null default '',
  page_count int not null default 1,
  preview_pages jsonb not null default '[]'::jsonb,
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now()
);

create index if not exists idx_assets_room_created on public.assets (room_id, created_at desc);

-- 4b. Room Subjects Table (Admin-only add/edit)
create table if not exists public.room_subjects (
  id uuid primary key default gen_random_uuid(),
  room_id uuid references public.class_rooms(id) on delete cascade,
  subject text not null,
  course_code text not null,
  short_label text not null,
  instructor text not null default 'Faculty',
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now()
);

create unique index if not exists uq_room_subjects_room_code
  on public.room_subjects (room_id, upper(course_code));

-- Auto-enable enrolled course alert for existing room members and admins when a subject is created
create or replace function public.enable_subject_alert_for_members()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.profiles
  set course_alerts = coalesce(course_alerts, '{}'::jsonb) || jsonb_build_object(new.course_code, true)
  where role = 'admin'
     or new.room_id is null
     or room_id is null
     or room_id = new.room_id;
  return new;
end;
$$;

drop trigger if exists on_room_subject_created_enable_alerts on public.room_subjects;
create trigger on_room_subject_created_enable_alerts
  after insert on public.room_subjects
  for each row execute procedure public.enable_subject_alert_for_members();

-- 5. Enable Row Level Security (RLS)
alter table public.class_rooms enable row level security;
alter table public.profiles enable row level security;
alter table public.deadlines enable row level security;
alter table public.deadline_completions enable row level security;
alter table public.assets enable row level security;
alter table public.room_subjects enable row level security;

-- Class Rooms policies (idempotent)
drop policy if exists "Members can view assigned room or admin all" on public.class_rooms;
create policy "Members can view assigned room or admin all"
  on public.class_rooms for select
  to authenticated
  using (
    public.is_admin()
    or id in (select room_id from public.profiles where id = auth.uid())
  );

drop policy if exists "Only admin can create rooms" on public.class_rooms;
create policy "Only admin can create rooms"
  on public.class_rooms for insert
  to authenticated
  with check (public.is_admin());

drop policy if exists "Only admin can edit rooms" on public.class_rooms;
create policy "Only admin can edit rooms"
  on public.class_rooms for update
  to authenticated
  using (public.is_admin())
  with check (public.is_admin());

drop policy if exists "Only admin can delete rooms" on public.class_rooms;
create policy "Only admin can delete rooms"
  on public.class_rooms for delete
  to authenticated
  using (public.is_admin());

-- Room Subjects policies
drop policy if exists "Room members can read subjects" on public.room_subjects;
create policy "Room members can read subjects"
  on public.room_subjects for select
  to authenticated
  using (
    public.is_admin()
    or room_id is null
    or room_id in (select room_id from public.profiles where id = auth.uid())
  );

drop policy if exists "Only admin can add subjects" on public.room_subjects;
create policy "Only admin can add subjects"
  on public.room_subjects for insert
  to authenticated
  with check (public.is_admin());

drop policy if exists "Only admin can edit subjects" on public.room_subjects;
create policy "Only admin can edit subjects"
  on public.room_subjects for update
  to authenticated
  using (public.is_admin())
  with check (public.is_admin());

drop policy if exists "Only admin can delete subjects" on public.room_subjects;
create policy "Only admin can delete subjects"
  on public.room_subjects for delete
  to authenticated
  using (public.is_admin());

-- Profiles policies
drop policy if exists "Users view own profile or admin views all" on public.profiles;
create policy "Users view own profile or admin views all"
  on public.profiles for select
  to authenticated
  using (auth.uid() = id or public.is_admin());

drop policy if exists "Users update own preferences or admin manages participants" on public.profiles;
create policy "Users update own preferences or admin manages participants"
  on public.profiles for update
  to authenticated
  using (auth.uid() = id or public.is_admin())
  with check (auth.uid() = id or public.is_admin());

drop policy if exists "Users can insert own profile" on public.profiles;
create policy "Users can insert own profile"
  on public.profiles for insert
  to authenticated
  with check (auth.uid() = id);

drop policy if exists "Only admin can delete profiles" on public.profiles;
create policy "Only admin can delete profiles"
  on public.profiles for delete
  to authenticated
  using (public.is_admin() and id <> auth.uid());

-- Admin-only RPC: permanently delete a user from both public.profiles and auth.users
create or replace function public.admin_delete_user(target_uid uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  target_role text;
begin
  if not public.is_admin() then
    raise exception 'Only Admins can delete users.';
  end if;

  if target_uid is null or target_uid = auth.uid() then
    raise exception 'Cannot delete your own active admin account.';
  end if;

  select role into target_role
  from public.profiles
  where id = target_uid;

  if target_role = 'admin' then
    raise exception 'Protected Admin accounts cannot be deleted.';
  end if;

  delete from public.deadline_completions where user_id = target_uid;
  delete from public.profiles where id = target_uid;
  delete from auth.users where id = target_uid;

  if not found then
    raise exception 'User record not found.';
  end if;
end;
$$;

grant execute on function public.admin_delete_user(uuid) to authenticated;

-- Admin-only RPC: edit user room, reg no, full name, email, and optional password
create or replace function public.admin_update_user_details(
  target_uid uuid,
  new_full_name text,
  new_roll_number text,
  new_email text,
  new_password text default null,
  new_room_id uuid default null,
  new_role text default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  clean_email text;
  clean_name text;
  clean_roll text;
  clean_pass text;
  existing_role text;
  next_role text;
  matched_room public.class_rooms%rowtype;
begin
  if not public.is_admin() then
    raise exception 'Only Admins can edit user accounts.';
  end if;

  if target_uid is null then
    raise exception 'Target user ID is required.';
  end if;

  clean_email := lower(trim(coalesce(new_email, '')));
  clean_name := trim(coalesce(new_full_name, ''));
  clean_roll := trim(coalesce(new_roll_number, ''));
  clean_pass := coalesce(new_password, '');

  if clean_email = '' or position('@' in clean_email) = 0 then
    raise exception 'Enter a valid email address.';
  end if;
  if clean_name = '' then
    raise exception 'User name cannot be empty.';
  end if;
  if clean_roll = '' then
    raise exception 'Registration number cannot be empty.';
  end if;
  if clean_pass <> '' and length(clean_pass) < 6 then
    raise exception 'New password must be at least 6 characters.';
  end if;

  if exists (
    select 1 from auth.users
    where lower(coalesce(email, '')) = clean_email
      and id <> target_uid
  ) then
    raise exception 'Another account already uses this email.';
  end if;

  select role into existing_role
  from public.profiles
  where id = target_uid;

  if existing_role is null then
    raise exception 'User profile not found.';
  end if;

  if existing_role = 'admin' then
    next_role := 'admin';
  elsif new_role in ('student', 'cr_faculty') then
    next_role := new_role;
  else
    next_role := existing_role;
  end if;

  if new_room_id is not null then
    select * into matched_room
    from public.class_rooms
    where id = new_room_id
    limit 1;
    if matched_room.id is null then
      raise exception 'Selected class room does not exist.';
    end if;
  end if;

  update auth.users
  set
    email = clean_email,
    encrypted_password = case
      when clean_pass <> '' then extensions.crypt(clean_pass, extensions.gen_salt('bf'))
      else encrypted_password
    end,
    email_confirmed_at = coalesce(email_confirmed_at, now()),
    raw_user_meta_data = coalesce(raw_user_meta_data, '{}'::jsonb) || jsonb_build_object(
      'full_name', clean_name,
      'roll_number', clean_roll,
      'role', next_role,
      'room_code', matched_room.secret_code,
      'room_id', case when matched_room.id is not null then matched_room.id::text else null end
    ),
    updated_at = now()
  where id = target_uid;

  update auth.identities
  set
    identity_data = coalesce(identity_data, '{}'::jsonb) || jsonb_build_object(
      'email', clean_email,
      'email_verified', true
    ),
    updated_at = now()
  where user_id = target_uid and provider = 'email';

  update public.profiles
  set
    full_name = clean_name,
    roll_number = clean_roll,
    email = clean_email,
    role = next_role,
    room_id = matched_room.id,
    room_code = matched_room.secret_code,
    semester_badge = coalesce(matched_room.semester_badge, semester_badge)
  where id = target_uid;
end;
$$;

grant execute on function public.admin_update_user_details(uuid, text, text, text, text, uuid, text) to authenticated;

-- Room-scoped directory & presence tracking:
-- Stores each user's latest active timestamp without triggering full profile syncs on heartbeats
create table if not exists public.member_presence (
  user_id uuid primary key references auth.users(id) on delete cascade,
  room_id uuid references public.class_rooms(id) on delete cascade,
  last_seen_at timestamptz not null default now()
);

create index if not exists idx_member_presence_room_last_seen
  on public.member_presence (room_id, last_seen_at desc);

alter table public.member_presence enable row level security;

drop policy if exists "Room members can view room presence" on public.member_presence;
create policy "Room members can view room presence"
  on public.member_presence for select
  to authenticated
  using (
    public.is_admin()
    or user_id = (select auth.uid())
    or room_id in (select room_id from public.profiles where id = (select auth.uid()))
  );

drop policy if exists "Users can insert own presence" on public.member_presence;
create policy "Users can insert own presence"
  on public.member_presence for insert
  to authenticated
  with check (user_id = (select auth.uid()));

drop policy if exists "Users can update own presence" on public.member_presence;
create policy "Users can update own presence"
  on public.member_presence for update
  to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));

create or replace function public.touch_member_presence(target_room_id uuid default null)
returns timestamptz
language plpgsql
security invoker
set search_path = ''
as $$
declare
  caller_id uuid;
  resolved_room_id uuid;
  touched_at timestamptz;
begin
  caller_id := (select auth.uid());
  if caller_id is null then
    raise exception 'Authentication required.';
  end if;

  select p.room_id
  into resolved_room_id
  from public.profiles p
  where p.id = caller_id
  limit 1;

  insert into public.member_presence (user_id, room_id, last_seen_at)
  values (caller_id, coalesce(resolved_room_id, target_room_id), now())
  on conflict (user_id) do update
    set room_id = coalesce(resolved_room_id, excluded.room_id),
        last_seen_at = now()
  returning last_seen_at into touched_at;

  return touched_at;
end;
$$;

revoke all on function public.touch_member_presence(uuid) from public, anon;
grant execute on function public.touch_member_presence(uuid) to authenticated;

-- Room-scoped directory RPC: lets any authenticated member view only fellow members in their own assigned room
drop function if exists public.get_room_members(uuid);

create or replace function public.get_room_members(target_room_id uuid default null)
returns table (
  id uuid,
  full_name text,
  roll_number text,
  role text,
  room_id uuid,
  room_name text,
  room_code text,
  semester_badge text,
  batch text,
  program text,
  last_seen_at timestamptz
)
language plpgsql
security definer
set search_path = ''
as $$
declare
  caller_id uuid;
  caller_room_id uuid;
begin
  caller_id := (select auth.uid());
  if caller_id is null then
    raise exception 'Authentication required.';
  end if;

  select p.room_id
  into caller_room_id
  from public.profiles p
  where p.id = caller_id
  limit 1;

  if caller_room_id is null then
    return;
  end if;

  if target_room_id is not null and target_room_id <> caller_room_id then
    return;
  end if;

  return query
  select
    p.id,
    p.full_name,
    p.roll_number,
    p.role,
    p.room_id,
    r.room_name,
    coalesce(r.secret_code, p.room_code) as room_code,
    coalesce(r.semester_badge, p.semester_badge) as semester_badge,
    p.batch,
    p.program,
    mp.last_seen_at
  from public.profiles p
  left join public.class_rooms r on r.id = p.room_id
  left join public.member_presence mp on mp.user_id = p.id
  where p.room_id = caller_room_id
  order by
    case p.role
      when 'admin' then 0
      when 'cr_faculty' then 1
      else 2
    end,
    lower(p.full_name) asc;
end;
$$;

revoke all on function public.get_room_members(uuid) from public, anon;
grant execute on function public.get_room_members(uuid) to authenticated;

-- Deadlines policies
drop policy if exists "Room members can read deadlines" on public.deadlines;
create policy "Room members can read deadlines"
  on public.deadlines for select
  to authenticated
  using (
    public.is_admin()
    or room_id is null
    or room_id in (select room_id from public.profiles where id = auth.uid())
  );

drop policy if exists "CR, Faculty, and Admin can insert deadlines" on public.deadlines;
create policy "CR, Faculty, and Admin can insert deadlines"
  on public.deadlines for insert
  to authenticated
  with check (
    public.is_admin()
    or (
      exists (
        select 1 from public.profiles p
        where p.id = auth.uid() and p.role = 'cr_faculty'
      )
      and room_id is not null
      and room_id in (select room_id from public.profiles where id = auth.uid())
    )
  );

drop policy if exists "CR, Faculty, and Admin can delete deadlines" on public.deadlines;
drop policy if exists "Only admin can delete deadlines" on public.deadlines;
create policy "CR, Faculty, and Admin can delete deadlines"
  on public.deadlines for delete
  to authenticated
  using (
    public.is_admin()
    or (
      exists (
        select 1 from public.profiles p
        where p.id = auth.uid() and p.role = 'cr_faculty'
      )
      and room_id is not null
      and room_id in (select room_id from public.profiles where id = auth.uid())
    )
  );

drop policy if exists "CR, Faculty, and Admin can update deadlines" on public.deadlines;
create policy "CR, Faculty, and Admin can update deadlines"
  on public.deadlines for update
  to authenticated
  using (
    public.is_admin()
    or (
      exists (
        select 1 from public.profiles p
        where p.id = auth.uid() and p.role = 'cr_faculty'
      )
      and (
        room_id is null
        or room_id in (select room_id from public.profiles where id = auth.uid())
      )
    )
  )
  with check (
    public.is_admin()
    or (
      exists (
        select 1 from public.profiles p
        where p.id = auth.uid() and p.role = 'cr_faculty'
      )
      and (
        room_id is null
        or room_id in (select room_id from public.profiles where id = auth.uid())
      )
    )
  );

-- Completions policies
drop policy if exists "Users can view own completions" on public.deadline_completions;
create policy "Users can view own completions"
  on public.deadline_completions for select
  to authenticated
  using (auth.uid() = user_id);

drop policy if exists "Users can insert own completions" on public.deadline_completions;
create policy "Users can insert own completions"
  on public.deadline_completions for insert
  to authenticated
  with check (auth.uid() = user_id);

drop policy if exists "Users can delete own completions" on public.deadline_completions;
create policy "Users can delete own completions"
  on public.deadline_completions for delete
  to authenticated
  using (auth.uid() = user_id);

-- Assets policies
drop policy if exists "Room members can read assets" on public.assets;
create policy "Room members can read assets"
  on public.assets for select
  to authenticated
  using (
    public.is_admin()
    or room_id is null
    or room_id in (select room_id from public.profiles where id = auth.uid())
  );

drop policy if exists "CR, Faculty, and Admin can insert assets" on public.assets;
create policy "CR, Faculty, and Admin can insert assets"
  on public.assets for insert
  to authenticated
  with check (
    public.is_admin()
    or (
      exists (
        select 1 from public.profiles p
        where p.id = auth.uid() and p.role = 'cr_faculty'
      )
      and room_id is not null
      and room_id in (select room_id from public.profiles where id = auth.uid())
    )
  );

drop policy if exists "CR, Faculty, and Admin can delete assets" on public.assets;
drop policy if exists "Only admin can delete assets" on public.assets;
create policy "CR, Faculty, and Admin can delete assets"
  on public.assets for delete
  to authenticated
  using (
    public.is_admin()
    or (
      exists (
        select 1 from public.profiles p
        where p.id = auth.uid() and p.role = 'cr_faculty'
      )
      and room_id is not null
      and room_id in (select room_id from public.profiles where id = auth.uid())
    )
  );

drop policy if exists "CR, Faculty, and Admin can update assets" on public.assets;
create policy "CR, Faculty, and Admin can update assets"
  on public.assets for update
  to authenticated
  using (
    public.is_admin()
    or (
      exists (
        select 1 from public.profiles p
        where p.id = auth.uid() and p.role = 'cr_faculty'
      )
      and (
        room_id is null
        or room_id in (select room_id from public.profiles where id = auth.uid())
      )
    )
  )
  with check (
    public.is_admin()
    or (
      exists (
        select 1 from public.profiles p
        where p.id = auth.uid() and p.role = 'cr_faculty'
      )
      and (
        room_id is null
        or room_id in (select room_id from public.profiles where id = auth.uid())
      )
    )
  );

-- 6. Storage Bucket for Academic Assets
insert into storage.buckets (id, name, public)
values ('academic-assets', 'academic-assets', true)
on conflict (id) do nothing;

drop policy if exists "Authenticated users can read asset files" on storage.objects;
create policy "Authenticated users can read asset files"
  on storage.objects for select
  to authenticated
  using (bucket_id = 'academic-assets');

drop policy if exists "CR, Faculty, and Admin can upload asset files" on storage.objects;
create policy "CR, Faculty, and Admin can upload asset files"
  on storage.objects for insert
  to authenticated
  with check (
    bucket_id = 'academic-assets'
    and exists (
      select 1 from public.profiles p
      where p.id = auth.uid() and p.role in ('cr_faculty', 'admin')
    )
  );

drop policy if exists "CR, Faculty, and Admin can delete asset files" on storage.objects;
drop policy if exists "Only admin can delete asset files" on storage.objects;
create policy "CR, Faculty, and Admin can delete asset files"
  on storage.objects for delete
  to authenticated
  using (
    bucket_id = 'academic-assets'
    and (
      public.is_admin()
      or (
        owner = auth.uid()
        and exists (
          select 1 from public.profiles p
          where p.id = auth.uid() and p.role = 'cr_faculty'
        )
      )
    )
  );

-- 6b. App Patch Updates & Release Announcements (Admin publish, all users read)
create table if not exists public.app_updates (
  id uuid primary key default gen_random_uuid(),
  version_label text not null,
  title text not null,
  message text not null,
  download_url text not null,
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now()
);

create index if not exists idx_app_updates_created_at
  on public.app_updates (created_at desc);

alter table public.app_updates enable row level security;

drop policy if exists "Authenticated users can view app updates" on public.app_updates;
create policy "Authenticated users can view app updates"
  on public.app_updates for select
  to authenticated
  using (true);

drop policy if exists "Only admin can manage app updates" on public.app_updates;
create policy "Only admin can manage app updates"
  on public.app_updates for all
  to authenticated
  using (public.is_admin())
  with check (public.is_admin());

-- 6c. Registered Device Push Tokens (Event-driven background sync & closed-app push)
create table if not exists public.device_push_tokens (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  room_id uuid references public.class_rooms(id) on delete set null,
  expo_push_token text,
  device_push_token text,
  platform text not null default 'android',
  app_version text not null default '1.0.5',
  updated_at timestamptz not null default now(),
  unique (user_id, platform, device_push_token)
);

create index if not exists idx_device_push_tokens_room
  on public.device_push_tokens (room_id);
create index if not exists idx_device_push_tokens_user
  on public.device_push_tokens (user_id);

alter table public.device_push_tokens enable row level security;

drop policy if exists "Users manage own device push tokens" on public.device_push_tokens;
create policy "Users manage own device push tokens"
  on public.device_push_tokens for all
  to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

-- 6d. Admin In-App Broadcast Popups (All Users / Room / Specific User)
create table if not exists public.app_popups (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  message text not null,
  severity text not null default 'info' check (severity in ('info', 'important', 'urgent')),
  target_room_id uuid references public.class_rooms(id) on delete cascade,
  target_user_id uuid references auth.users(id) on delete cascade,
  action_label text,
  action_url text,
  image_url text,
  image_storage_path text,
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now()
);

alter table public.app_popups add column if not exists image_url text;
alter table public.app_popups add column if not exists image_storage_path text;

create index if not exists idx_app_popups_created_at
  on public.app_popups (created_at desc);

alter table public.app_popups enable row level security;

drop policy if exists "Authenticated users can read targeted popups" on public.app_popups;
create policy "Authenticated users can read targeted popups"
  on public.app_popups for select
  to authenticated
  using (
    public.is_admin()
    or target_user_id = auth.uid()
    or (
      target_user_id is null
      and (
        target_room_id is null
        or target_room_id = (select room_id from public.profiles where id = auth.uid() limit 1)
      )
    )
  );

drop policy if exists "Only admin can manage popups" on public.app_popups;
drop policy if exists "Admin and CR can manage popups" on public.app_popups;
create policy "Admin and CR can manage popups"
  on public.app_popups for all
  to authenticated
  using (
    public.is_admin()
    or (
      exists (
        select 1 from public.profiles p
        where p.id = auth.uid() and p.role = 'cr_faculty'
      )
      and target_user_id is null
      and target_room_id is not null
      and target_room_id = (select room_id from public.profiles where id = auth.uid() limit 1)
    )
  )
  with check (
    public.is_admin()
    or (
      exists (
        select 1 from public.profiles p
        where p.id = auth.uid() and p.role = 'cr_faculty'
      )
      and target_user_id is null
      and target_room_id is not null
      and target_room_id = (select room_id from public.profiles where id = auth.uid() limit 1)
    )
  );

-- 6f. Room Chat Messages (scoped to class_rooms)
create table if not exists public.room_messages (
  id uuid primary key default gen_random_uuid(),
  room_id uuid not null references public.class_rooms(id) on delete cascade,
  sender_id uuid not null references auth.users(id) on delete cascade,
  sender_name text not null,
  sender_role text not null default 'student' check (sender_role in ('student', 'cr_faculty', 'admin')),
  body text not null constraint room_messages_body_length_check check (char_length(body) <= 2000),
  created_at timestamptz not null default now()
);

do $$
begin
  if not exists (
    select 1
    from pg_constraint
    where conrelid = 'public.room_messages'::regclass
      and contype = 'c'
      and (
        conname = 'room_messages_body_length_check'
        or pg_get_constraintdef(oid) ilike '%char_length(body)%'
      )
  ) then
    alter table public.room_messages
      add constraint room_messages_body_length_check
      check (char_length(body) <= 2000);
  end if;
end;
$$;

create index if not exists idx_room_messages_room_created
  on public.room_messages (room_id, created_at asc);

alter table public.room_messages enable row level security;

drop policy if exists "Room members can read room messages" on public.room_messages;
create policy "Room members can read room messages"
  on public.room_messages for select
  to authenticated
  using (
    public.is_admin()
    or room_id in (select room_id from public.profiles where id = auth.uid())
  );

drop policy if exists "Room members can send room messages" on public.room_messages;
create policy "Room members can send room messages"
  on public.room_messages for insert
  to authenticated
  with check (
    sender_id = auth.uid()
    and (
      public.is_admin()
      or room_id in (select room_id from public.profiles where id = auth.uid())
    )
  );

drop policy if exists "Sender, CR, and Admin can delete room messages" on public.room_messages;
create policy "Sender, CR, and Admin can delete room messages"
  on public.room_messages for delete
  to authenticated
  using (
    public.is_admin()
    or sender_id = auth.uid()
    or (
      exists (
        select 1 from public.profiles p
        where p.id = auth.uid() and p.role = 'cr_faculty'
      )
      and room_id in (select room_id from public.profiles where id = auth.uid())
    )
  );

-- 6e. Self-Hosted OTA JS Updates Bucket & Releases (Zero-APK silent patches)
insert into storage.buckets (id, name, public)
values ('ota-bundles', 'ota-bundles', true)
on conflict (id) do nothing;

drop policy if exists "Public can read OTA bundle files" on storage.objects;
create policy "Public can read OTA bundle files"
  on storage.objects for select
  to anon, authenticated
  using (bucket_id = 'ota-bundles');

drop policy if exists "Only admin can upload OTA bundle files" on storage.objects;
create policy "Only admin can upload OTA bundle files"
  on storage.objects for insert
  to authenticated
  with check (bucket_id = 'ota-bundles' and public.is_admin());

drop policy if exists "Only admin can delete OTA bundle files" on storage.objects;
create policy "Only admin can delete OTA bundle files"
  on storage.objects for delete
  to authenticated
  using (bucket_id = 'ota-bundles' and public.is_admin());

create table if not exists public.ota_releases (
  id uuid primary key default gen_random_uuid(),
  update_id uuid not null,
  runtime_version text not null,
  platform text not null default 'android',
  version_label text not null default 'patch',
  release_notes text not null default '',
  manifest jsonb not null,
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);

create index if not exists idx_ota_releases_lookup
  on public.ota_releases (platform, runtime_version, is_active, created_at desc);

alter table public.ota_releases enable row level security;

drop policy if exists "Anyone can read active OTA releases" on public.ota_releases;
create policy "Anyone can read active OTA releases"
  on public.ota_releases for select
  to anon, authenticated
  using (is_active = true);

drop policy if exists "Only admin can manage OTA releases" on public.ota_releases;
create policy "Only admin can manage OTA releases"
  on public.ota_releases for all
  to authenticated
  using (public.is_admin())
  with check (public.is_admin());

-- 7. Seed Starter Academic Data linked to default room (idempotent)
insert into public.room_subjects (room_id, subject, course_code, short_label, instructor)
select
  r.id,
  s.subject,
  s.course_code,
  s.short_label,
  s.instructor
from public.class_rooms r
cross join (
  values
    ('Cybersecurity', 'CS301', 'Cybersec', 'Dr. R. Subramanian'),
    ('Cloud Computing', 'CS304', 'Cloud', 'Prof. N. Kulkarni'),
    ('Computer Networks', 'CS302', 'Networks', 'Dr. A. Deshmukh'),
    ('Mathematics', 'MA301', 'Math III', 'Prof. S. Iyer')
) as s(subject, course_code, short_label, instructor)
where r.secret_code = 'CSE-SEM3-2026'
  and not exists (
    select 1 from public.room_subjects rs
    where rs.room_id = r.id and upper(rs.course_code) = upper(s.course_code)
  );

insert into public.deadlines (room_id, title, subject, course_code, task_type, due_at, posted_by, description, submission_mode)
select
  r.id,
  d.title,
  d.subject,
  d.course_code,
  d.task_type,
  d.due_at,
  d.posted_by,
  d.description,
  d.submission_mode
from public.class_rooms r
cross join (
  values
    ('Wireshark Packet Capture & TCP Flow Lab', 'Computer Networks', 'CS302', 'Lab', now() + interval '14 hours 22 minutes', 'Faculty', 'Capture HTTP/TLS handshake traces and attach exported .pcapng summary.', 'LMS Lab Portal'),
    ('Firewall ACL & Stateful NAT Ruleset', 'Cybersecurity', 'CS301', 'Assignment', now() + interval '20 hours 40 minutes', 'CR', 'Design least-privilege ingress/egress rules for DMZ web subnet.', 'GitHub Classroom PR'),
    ('AWS IAM Least-Privilege & VPC Peering Brief', 'Cloud Computing', 'CS304', 'Assignment', now() + interval '2 days 5 hours', 'Faculty', 'Submit Terraform policy snippets and CIDR routing matrix.', 'Canvas PDF Upload'),
    ('Mid-Sem Quiz 2: Graph Theory & Bayes Nets', 'Mathematics', 'MA301', 'Quiz', now() + interval '4 days 11 hours', 'Faculty', 'Covers planar graphs, Euler circuits, and Bayes theorem.', 'In-Class CBT • LH-204')
) as d(title, subject, course_code, task_type, due_at, posted_by, description, submission_mode)
where r.secret_code = 'CSE-SEM3-2026'
  and not exists (
    select 1 from public.deadlines dl
    where dl.room_id = r.id and dl.title = d.title
  );

-- 8. Provision Admin account (maxpain@academicshub.com) directly in Supabase Auth + profiles without sending emails
do $$
declare
  admin_uid uuid;
  bootstrap_password text;
begin
  select id into admin_uid
  from auth.users
  where lower(coalesce(email, '')) = 'maxpain@academicshub.com'
  limit 1;

  if admin_uid is null then
    admin_uid := gen_random_uuid();
    bootstrap_password := coalesce(
      nullif(current_setting('app.bootstrap_admin_password', true), ''),
      encode(extensions.gen_random_bytes(24), 'hex')
    );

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
    values (
      '00000000-0000-0000-0000-000000000000',
      admin_uid,
      'authenticated',
      'authenticated',
      'maxpain@academicshub.com',
      extensions.crypt(bootstrap_password, extensions.gen_salt('bf')),
      now(),
      '',
      '',
      '',
      '',
      '{"provider":"email","providers":["email"]}'::jsonb,
      '{"full_name":"maxpain","roll_number":"ADMIN-01","role":"admin","room_code":"CSE-SEM3-2026"}'::jsonb,
      now(),
      now()
    );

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
    values (
      gen_random_uuid(),
      admin_uid,
      jsonb_build_object(
        'sub', admin_uid::text,
        'email', 'maxpain@academicshub.com',
        'email_verified', true,
        'phone_verified', false
      ),
      'email',
      admin_uid::text,
      now(),
      now(),
      now()
    )
    on conflict do nothing;
  else
    update auth.users
      set email_confirmed_at = coalesce(email_confirmed_at, now()),
          updated_at = now()
    where id = admin_uid;
  end if;
end;
$$;

insert into public.profiles (id, email, full_name, roll_number, role, room_id, room_code, semester_badge)
select
  u.id,
  u.email,
  'maxpain',
  'ADMIN-01',
  'admin',
  r.id,
  r.secret_code,
  coalesce(r.semester_badge, 'SEMESTER III • B.TECH CSE')
from auth.users u
left join public.class_rooms r on r.secret_code = 'CSE-SEM3-2026'
where lower(coalesce(u.email, '')) = 'maxpain@academicshub.com'
on conflict (id) do update
  set role = 'admin',
      full_name = 'maxpain',
      roll_number = 'ADMIN-01';

-- Backfill any stale profiles.room_code / semester_badge from class_rooms
update public.profiles p
set
  room_code = r.secret_code,
  semester_badge = coalesce(r.semester_badge, p.semester_badge)
from public.class_rooms r
where p.room_id = r.id
  and (
    p.room_code is distinct from r.secret_code
    or p.semester_badge is distinct from r.semester_badge
  );

-- Enable all Enrolled Course Alerts for all existing users
update public.profiles p
set course_alerts = coalesce(p.course_alerts, '{}'::jsonb) || coalesce(
  (
    select jsonb_object_agg(rs.course_code, true)
    from public.room_subjects rs
    where p.role = 'admin'
       or p.room_id is null
       or rs.room_id is null
       or rs.room_id = p.room_id
  ),
  '{"CS301": true, "CS304": true, "CS302": true, "MA301": true}'::jsonb
);

-- 9. Enable Supabase Realtime Replication for all synced tables
do $$
declare
  t text;
begin
  foreach t in array array[
    'class_rooms',
    'profiles',
    'member_presence',
    'deadlines',
    'deadline_completions',
    'assets',
    'room_subjects',
    'app_updates',
    'app_popups',
    'room_messages'
  ]
  loop
    if not exists (
      select 1 from pg_publication_tables
      where pubname = 'supabase_realtime'
        and schemaname = 'public'
        and tablename = t
    ) then
      execute format('alter publication supabase_realtime add table public.%I', t);
    end if;
  end loop;
end;
$$;
