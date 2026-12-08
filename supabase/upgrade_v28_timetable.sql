-- Samay v2.8 Migration Script — University Class Timetable (Mon-Sat, Labs, Split Batches)
-- Safe and idempotent to run multiple times in Supabase Dashboard -> SQL Editor.

create table if not exists public.room_timetables (
  room_id uuid primary key references public.class_rooms(id) on delete cascade,
  semester_label text not null default '2026-27 (EVEN SEM)',
  department_name text not null default '',
  class_teacher text not null default '',
  default_room_no text not null default '',
  batches jsonb not null default '["E1","E2"]'::jsonb,
  period_definitions jsonb not null default '[
    {"periodNumber":1,"label":"Period 1","startTime":"09:00","endTime":"09:55","isBreak":false,"sortOrder":1},
    {"periodNumber":2,"label":"Period 2","startTime":"09:55","endTime":"10:50","isBreak":false,"sortOrder":2},
    {"periodNumber":3,"label":"Period 3","startTime":"11:05","endTime":"12:00","isBreak":false,"sortOrder":3},
    {"periodNumber":4,"label":"Period 4","startTime":"12:00","endTime":"12:55","isBreak":false,"sortOrder":4},
    {"periodNumber":0,"label":"Lunch Break","startTime":"12:55","endTime":"13:45","isBreak":true,"sortOrder":5},
    {"periodNumber":5,"label":"Period 5","startTime":"13:45","endTime":"14:40","isBreak":false,"sortOrder":6},
    {"periodNumber":6,"label":"Period 6","startTime":"14:40","endTime":"15:35","isBreak":false,"sortOrder":7}
  ]'::jsonb,
  source_image_url text,
  updated_by uuid references auth.users(id) on delete set null,
  updated_at timestamptz not null default now()
);

create table if not exists public.room_timetable_slots (
  id uuid primary key default gen_random_uuid(),
  room_id uuid not null references public.class_rooms(id) on delete cascade,
  day_of_week smallint not null check (day_of_week between 1 and 6),
  start_period smallint not null check (start_period between 1 and 10),
  period_span smallint not null default 1 check (period_span between 1 and 4),
  batch text not null default 'ALL',
  slot_kind text not null default 'lecture' check (slot_kind in ('lecture', 'lab', 'activity', 'free')),
  course_code text not null default '',
  course_name text not null default '',
  faculty_name text not null default '',
  room_override text not null default '',
  notes text not null default '',
  is_cancelled boolean not null default false,
  updated_at timestamptz not null default now()
);

create index if not exists idx_room_timetable_slots_lookup
  on public.room_timetable_slots (room_id, day_of_week, start_period);

alter table public.room_timetables enable row level security;
alter table public.room_timetable_slots enable row level security;

-- room_timetables policies
drop policy if exists "Room members can read room timetable meta" on public.room_timetables;
create policy "Room members can read room timetable meta"
  on public.room_timetables for select
  to authenticated
  using (
    public.is_admin()
    or room_id in (select room_id from public.profiles where id = auth.uid())
  );

drop policy if exists "CR, Faculty, and Admin can manage room timetable meta" on public.room_timetables;
create policy "CR, Faculty, and Admin can manage room timetable meta"
  on public.room_timetables for all
  to authenticated
  using (
    public.is_admin()
    or (
      exists (
        select 1 from public.profiles p
        where p.id = auth.uid() and p.role = 'cr_faculty'
      )
      and room_id in (select room_id from public.profiles where id = auth.uid())
    )
  )
  with check (
    public.is_admin()
    or (
      exists (
        select 1 from public.profiles p
        where p.id = auth.uid() and p.role = 'cr_faculty'
      )
      and room_id in (select room_id from public.profiles where id = auth.uid())
    )
  );

-- room_timetable_slots policies
drop policy if exists "Room members can read room timetable slots" on public.room_timetable_slots;
create policy "Room members can read room timetable slots"
  on public.room_timetable_slots for select
  to authenticated
  using (
    public.is_admin()
    or room_id in (select room_id from public.profiles where id = auth.uid())
  );

drop policy if exists "CR, Faculty, and Admin can manage room timetable slots" on public.room_timetable_slots;
create policy "CR, Faculty, and Admin can manage room timetable slots"
  on public.room_timetable_slots for all
  to authenticated
  using (
    public.is_admin()
    or (
      exists (
        select 1 from public.profiles p
        where p.id = auth.uid() and p.role = 'cr_faculty'
      )
      and room_id in (select room_id from public.profiles where id = auth.uid())
    )
  )
  with check (
    public.is_admin()
    or (
      exists (
        select 1 from public.profiles p
        where p.id = auth.uid() and p.role = 'cr_faculty'
      )
      and room_id in (select room_id from public.profiles where id = auth.uid())
    )
  );

-- Enable Realtime updates
do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'room_timetables'
  ) then
    alter publication supabase_realtime add table public.room_timetables;
  end if;

  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'room_timetable_slots'
  ) then
    alter publication supabase_realtime add table public.room_timetable_slots;
  end if;
end;
$$;
