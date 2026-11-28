-- Safe, idempotent migration adding room-scoped member presence & last-seen tracking
-- Run once in Supabase Dashboard -> SQL Editor (also included in supabase/schema.sql).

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

-- Server-clock RPC for updating the authenticated caller's last_seen_at timestamp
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

-- Drop first because PostgreSQL cannot alter the RETURNS TABLE signature via CREATE OR REPLACE alone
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

do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'member_presence'
  ) then
    alter publication supabase_realtime add table public.member_presence;
  end if;
end;
$$;
