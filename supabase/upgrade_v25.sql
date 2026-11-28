-- Vuhoo v2.5 Migration Script
-- Safe to run multiple times in Supabase SQL Editor.

-- 1) Allow presentations, videos, images, and general files in assets.file_type
do $$
declare
  c record;
begin
  for c in
    select conname
    from pg_constraint
    where conrelid = 'public.assets'::regclass
      and contype = 'c'
      and pg_get_constraintdef(oid) ilike '%file_type%'
  loop
    execute format('alter table public.assets drop constraint if exists %I', c.conname);
  end loop;
end;
$$;

alter table public.assets
  add constraint assets_file_type_check
  check (file_type in ('PDF', 'ZIP', 'DOCX', 'PPT', 'VIDEO', 'IMAGE', 'FILE'));

-- 2) Lock down cross-room CR inserts/deletes and storage object ownership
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

drop policy if exists "Only admin can delete deadlines" on public.deadlines;
drop policy if exists "CR, Faculty, and Admin can delete deadlines" on public.deadlines;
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

drop policy if exists "Only admin can delete assets" on public.assets;
drop policy if exists "CR, Faculty, and Admin can delete assets" on public.assets;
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

drop policy if exists "Only admin can delete asset files" on storage.objects;
drop policy if exists "CR, Faculty, and Admin can delete asset files" on storage.objects;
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

-- 2b) Prevent non-admin privilege escalation or room reassignment on public.profiles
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

-- 3) Allow CR (cr_faculty) to create and manage room-scoped in-app announcements/popups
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

-- 4) Room Member Chat table & Realtime
create table if not exists public.room_messages (
  id uuid primary key default gen_random_uuid(),
  room_id uuid not null references public.class_rooms(id) on delete cascade,
  sender_id uuid not null references auth.users(id) on delete cascade,
  sender_name text not null,
  sender_role text not null default 'student' check (sender_role in ('student', 'cr_faculty', 'admin')),
  body text not null,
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

do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'room_messages'
  ) then
    alter publication supabase_realtime add table public.room_messages;
  end if;
end;
$$;
