-- Samay v2.6 Migration Script (v1.0.18: Demo & Customizable Avatars + Personal 1-on-1 DM Chat)
-- Safe and idempotent to run multiple times in Supabase SQL Editor.

-- ============================================================
-- 1) Avatar Support on public.profiles + Auto Demo Generator
-- ============================================================

create or replace function public.default_avatar_config(seed_id uuid)
returns jsonb
language plpgsql
immutable
set search_path = ''
as $$
declare
  clean_hex text;
  b0 int;
  b1 int;
  b2 int;
  b3 int;
  b4 int;
  b5 int;
  genders text[] := array['male', 'female', 'neutral'];
  skins text[] := array[
    '#FAD6BF', '#F0C0A0', '#E0A882', '#C88A60', '#A66D46', '#7F4E2E', '#57331D'
  ];
  male_hairs text[] := array['shortCrop', 'spiky', 'sidePart', 'curly', 'buzz'];
  female_hairs text[] := array['longStraight', 'wavyShoulder', 'ponytail', 'bob', 'bun'];
  neutral_hairs text[] := array['sidePart', 'curly', 'wavyShoulder', 'bob', 'shortCrop'];
  hair_colors text[] := array[
    '#1A1D24', '#3B261D', '#6B4226', '#8C3B2B', '#C89238', '#4F5666'
  ];
  shirt_styles text[] := array['crewTee', 'collarPolo', 'hoodie', 'vNeck'];
  shirt_colors text[] := array[
    '#0070F3', '#10B981', '#F97316', '#8B5CF6', '#E11D48', '#0F766E', '#334155'
  ];
  bg_colors text[] := array[
    '#E8F1FE', '#ECFDF5', '#FFF7ED', '#F5F3FF', '#F0FDFA'
  ];
  chosen_gender text;
  chosen_hair text;
begin
  clean_hex := replace(coalesce(seed_id::text, '000000000000'), '-', '');
  b0 := ('x' || substr(clean_hex, 1, 2))::bit(8)::int;
  b1 := ('x' || substr(clean_hex, 3, 2))::bit(8)::int;
  b2 := ('x' || substr(clean_hex, 5, 2))::bit(8)::int;
  b3 := ('x' || substr(clean_hex, 7, 2))::bit(8)::int;
  b4 := ('x' || substr(clean_hex, 9, 2))::bit(8)::int;
  b5 := ('x' || substr(clean_hex, 11, 2))::bit(8)::int;

  chosen_gender := genders[1 + (b0 % 3)];
  if chosen_gender = 'male' then
    chosen_hair := male_hairs[1 + (b2 % array_length(male_hairs, 1))];
  elsif chosen_gender = 'female' then
    chosen_hair := female_hairs[1 + (b2 % array_length(female_hairs, 1))];
  else
    chosen_hair := neutral_hairs[1 + (b2 % array_length(neutral_hairs, 1))];
  end if;

  return jsonb_build_object(
    'gender', chosen_gender,
    'skinColor', skins[1 + (b1 % array_length(skins, 1))],
    'hairStyle', chosen_hair,
    'hairColor', hair_colors[1 + (b3 % array_length(hair_colors, 1))],
    'shirtStyle', shirt_styles[1 + (b4 % array_length(shirt_styles, 1))],
    'shirtColor', shirt_colors[1 + (b5 % array_length(shirt_colors, 1))],
    'eyeStyle', 'classic',
    'mouthStyle', 'smile',
    'accessory', case when (b0 + b5) % 5 = 0 then 'glasses' else 'none' end,
    'bgColor', bg_colors[1 + ((b1 + b4) % array_length(bg_colors, 1))]
  );
end;
$$;

alter table public.profiles
  add column if not exists avatar_config jsonb not null default '{}'::jsonb;

do $$
begin
  if not exists (
    select 1
    from pg_constraint
    where conrelid = 'public.profiles'::regclass
      and conname = 'profiles_avatar_config_size_check'
  ) then
    alter table public.profiles
      add constraint profiles_avatar_config_size_check
      check (pg_column_size(avatar_config) <= 4096);
  end if;
end;
$$;

-- Backfill any existing users without a customized avatar so everyone starts with a demo avatar
update public.profiles
set avatar_config = public.default_avatar_config(id)
where avatar_config is null
   or avatar_config = '{}'::jsonb;

-- Ensure newly created users always receive an automatic demo avatar in handle_new_user()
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
    id, email, full_name, roll_number, role, room_id, room_code, semester_badge, course_alerts, avatar_config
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
    default_course_alerts,
    public.default_avatar_config(new.id)
  )
  on conflict (id) do nothing;

  return new;
end;
$$;

-- Expose avatar_config safely in get_room_members() without leaking private profile fields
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
  last_seen_at timestamptz,
  avatar_config jsonb
)
language plpgsql
security definer
set search_path = ''
as $$
declare
  caller_id uuid;
  caller_room_id uuid;
  caller_is_admin boolean;
begin
  caller_id := (select auth.uid());
  if caller_id is null then
    raise exception 'Authentication required.';
  end if;

  select
    p.room_id,
    (p.role = 'admin')
  into caller_room_id, caller_is_admin
  from public.profiles p
  where p.id = caller_id
  limit 1;

  if not coalesce(caller_is_admin, false) then
    if caller_room_id is null then
      return;
    end if;
    if target_room_id is not null and target_room_id <> caller_room_id then
      return;
    end if;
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
    mp.last_seen_at,
    case
      when p.avatar_config is null or p.avatar_config = '{}'::jsonb
        then public.default_avatar_config(p.id)
      else p.avatar_config
    end as avatar_config
  from public.profiles p
  left join public.class_rooms r on r.id = p.room_id
  left join public.member_presence mp on mp.user_id = p.id
  where (
    coalesce(caller_is_admin, false)
    and (target_room_id is null or p.room_id = target_room_id)
  ) or (
    not coalesce(caller_is_admin, false)
    and p.room_id = caller_room_id
  )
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

-- ============================================================
-- 2) Personal 1-on-1 Direct Messaging (DM) Tables & Strict RLS
-- ============================================================

create table if not exists public.dm_conversations (
  id uuid primary key default gen_random_uuid(),
  user_low uuid not null references auth.users(id) on delete cascade,
  user_high uuid not null references auth.users(id) on delete cascade,
  room_id uuid references public.class_rooms(id) on delete set null,
  last_message_text text not null default '',
  last_message_sender_id uuid references auth.users(id) on delete set null,
  last_message_at timestamptz not null default now(),
  user_low_last_read_at timestamptz not null default now(),
  user_high_last_read_at timestamptz not null default now(),
  created_at timestamptz not null default now(),
  constraint dm_conversations_distinct_users check (user_low <> user_high),
  constraint dm_conversations_canonical_order check (user_low < user_high),
  constraint dm_conversations_pair_unique unique (user_low, user_high)
);

create index if not exists idx_dm_conversations_user_low_last
  on public.dm_conversations (user_low, last_message_at desc);

create index if not exists idx_dm_conversations_user_high_last
  on public.dm_conversations (user_high, last_message_at desc);

create table if not exists public.dm_messages (
  id uuid primary key default gen_random_uuid(),
  conversation_id uuid not null references public.dm_conversations(id) on delete cascade,
  sender_id uuid not null references auth.users(id) on delete cascade,
  body text not null check (char_length(trim(body)) between 1 and 2000),
  reply_to_id uuid references public.dm_messages(id) on delete set null,
  reply_preview text,
  is_deleted boolean not null default false,
  created_at timestamptz not null default now()
);

create index if not exists idx_dm_messages_conv_created
  on public.dm_messages (conversation_id, created_at desc);

alter table public.dm_conversations enable row level security;
alter table public.dm_messages enable row level security;

-- Participant-only read on dm_conversations (updates handled via RPC/trigger)
drop policy if exists "Participants can view own dm conversations" on public.dm_conversations;
create policy "Participants can view own dm conversations"
  on public.dm_conversations for select
  to authenticated
  using (
    user_low = (select auth.uid())
    or user_high = (select auth.uid())
  );

-- Participant-only read/write/unsend on dm_messages
drop policy if exists "Participants can read dm messages" on public.dm_messages;
create policy "Participants can read dm messages"
  on public.dm_messages for select
  to authenticated
  using (
    exists (
      select 1
      from public.dm_conversations c
      where c.id = dm_messages.conversation_id
        and (c.user_low = (select auth.uid()) or c.user_high = (select auth.uid()))
    )
  );

drop policy if exists "Participants can send dm messages" on public.dm_messages;
create policy "Participants can send dm messages"
  on public.dm_messages for insert
  to authenticated
  with check (
    sender_id = (select auth.uid())
    and exists (
      select 1
      from public.dm_conversations c
      where c.id = dm_messages.conversation_id
        and (c.user_low = (select auth.uid()) or c.user_high = (select auth.uid()))
    )
  );

drop policy if exists "Senders can unsend own dm messages" on public.dm_messages;
create policy "Senders can unsend own dm messages"
  on public.dm_messages for update
  to authenticated
  using (sender_id = (select auth.uid()))
  with check (sender_id = (select auth.uid()));

drop policy if exists "Senders can delete own dm messages" on public.dm_messages;
create policy "Senders can delete own dm messages"
  on public.dm_messages for delete
  to authenticated
  using (sender_id = (select auth.uid()));

-- Keep dm_conversations summary & sender read cursor synchronized on every DM insert/unsend
create or replace function public.sync_dm_conversation_on_message()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  preview text;
begin
  if tg_op = 'INSERT' then
    preview := case
      when new.is_deleted then 'Message deleted'
      else left(trim(new.body), 240)
    end;
    update public.dm_conversations
    set
      last_message_text = preview,
      last_message_sender_id = new.sender_id,
      last_message_at = new.created_at,
      user_low_last_read_at = case
        when user_low = new.sender_id then greatest(user_low_last_read_at, new.created_at)
        else user_low_last_read_at
      end,
      user_high_last_read_at = case
        when user_high = new.sender_id then greatest(user_high_last_read_at, new.created_at)
        else user_high_last_read_at
      end
    where id = new.conversation_id;
    return new;
  elsif tg_op = 'UPDATE' then
    if new.is_deleted and not old.is_deleted then
      update public.dm_conversations
      set last_message_text = 'Message deleted'
      where id = new.conversation_id
        and last_message_sender_id = new.sender_id
        and last_message_at <= new.created_at + interval '1 second';
    end if;
    return new;
  end if;
  return new;
end;
$$;

drop trigger if exists on_dm_message_sync_conversation on public.dm_messages;
create trigger on_dm_message_sync_conversation
  after insert or update of is_deleted on public.dm_messages
  for each row execute procedure public.sync_dm_conversation_on_message();

-- Atomic canonical conversation lookup/creator RPC
create or replace function public.get_or_create_dm_conversation(peer_id uuid)
returns public.dm_conversations
language plpgsql
security definer
set search_path = ''
as $$
declare
  caller_id uuid;
  caller_role text;
  caller_room_id uuid;
  peer_role text;
  peer_room_id uuid;
  low_id uuid;
  high_id uuid;
  result_row public.dm_conversations%rowtype;
begin
  caller_id := (select auth.uid());
  if caller_id is null then
    raise exception 'Authentication required.';
  end if;
  if peer_id is null or peer_id = caller_id then
    raise exception 'Choose another member to start a direct chat.';
  end if;

  select p.role, p.room_id
  into caller_role, caller_room_id
  from public.profiles p
  where p.id = caller_id
  limit 1;

  select p.role, p.room_id
  into peer_role, peer_room_id
  from public.profiles p
  where p.id = peer_id
  limit 1;

  if peer_role is null then
    raise exception 'Member account was not found.';
  end if;

  if caller_role <> 'admin'
     and peer_role <> 'admin'
     and (caller_room_id is null or caller_room_id <> peer_room_id) then
    raise exception 'Direct messages are limited to members in your class room or Admin.';
  end if;

  low_id := least(caller_id, peer_id);
  high_id := greatest(caller_id, peer_id);

  insert into public.dm_conversations (user_low, user_high, room_id)
  values (low_id, high_id, coalesce(caller_room_id, peer_room_id))
  on conflict (user_low, user_high) do nothing;

  select *
  into result_row
  from public.dm_conversations
  where user_low = low_id
    and user_high = high_id
  limit 1;

  return result_row;
end;
$$;

revoke all on function public.get_or_create_dm_conversation(uuid) from public, anon;
grant execute on function public.get_or_create_dm_conversation(uuid) to authenticated;

-- Server-enforced read receipt cursor update (caller can only mark their own cursor)
create or replace function public.mark_dm_conversation_read(conv_id uuid)
returns timestamptz
language plpgsql
security definer
set search_path = ''
as $$
declare
  caller_id uuid;
  read_ts timestamptz;
begin
  caller_id := (select auth.uid());
  if caller_id is null then
    raise exception 'Authentication required.';
  end if;

  read_ts := now();

  update public.dm_conversations
  set
    user_low_last_read_at = case
      when user_low = caller_id then greatest(user_low_last_read_at, read_ts)
      else user_low_last_read_at
    end,
    user_high_last_read_at = case
      when user_high = caller_id then greatest(user_high_last_read_at, read_ts)
      else user_high_last_read_at
    end
  where id = conv_id
    and (user_low = caller_id or user_high = caller_id);

  return read_ts;
end;
$$;

revoke all on function public.mark_dm_conversation_read(uuid) from public, anon;
grant execute on function public.mark_dm_conversation_read(uuid) to authenticated;

-- Enable Supabase Realtime for DM tables
do $$
declare
  t text;
begin
  foreach t in array array['dm_conversations', 'dm_messages']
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
