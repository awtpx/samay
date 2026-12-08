-- Samay v2.9 Migration Script — Production Multi-College Rooms & Dynamic Timetables
-- Safe and idempotent to run multiple times in Supabase Dashboard -> SQL Editor.

-- 1) Add University, Department, and Section metadata to public.class_rooms
alter table public.class_rooms
  add column if not exists university text not null default '',
  add column if not exists department text not null default '',
  add column if not exists section text not null default '';

-- 2) Update verify_room_code RPC so Registration displays full class hierarchy
drop function if exists public.verify_room_code(text);
create function public.verify_room_code(code_input text)
returns table (
  id uuid,
  room_name text,
  semester_badge text,
  secret_code text,
  university text,
  department text,
  section text
)
language sql
security definer
set search_path = ''
as $$
  select
    r.id,
    r.room_name,
    r.semester_badge,
    r.secret_code,
    r.university,
    r.department,
    r.section
  from public.class_rooms r
  where upper(trim(r.secret_code)) = upper(trim(code_input))
  limit 1;
$$;

grant execute on function public.verify_room_code(text) to anon, authenticated;

-- 3) Add working_days (e.g. Mon-Fri vs Mon-Sat) on public.room_timetables
alter table public.room_timetables
  add column if not exists working_days jsonb not null default '[1,2,3,4,5,6]'::jsonb;

-- 4) Widen start_period (1..16) and period_span (1..8) on public.room_timetable_slots
do $$
declare
  c record;
begin
  for c in
    select conname
    from pg_constraint
    where conrelid = 'public.room_timetable_slots'::regclass
      and contype = 'c'
      and (
        pg_get_constraintdef(oid) ilike '%start_period%'
        or pg_get_constraintdef(oid) ilike '%period_span%'
      )
  loop
    execute format('alter table public.room_timetable_slots drop constraint if exists %I', c.conname);
  end loop;
end;
$$;

alter table public.room_timetable_slots
  add constraint room_timetable_slots_start_period_check
    check (start_period between 1 and 16),
  add constraint room_timetable_slots_period_span_check
    check (period_span between 1 and 8);
