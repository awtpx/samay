-- Samay v3.0 Migration Script — Room Class Teacher & Clean Generic Defaults
-- Safe and idempotent to run multiple times in Supabase Dashboard -> SQL Editor.

-- 1) Add Class Teacher column directly to public.class_rooms
alter table public.class_rooms
  add column if not exists class_teacher text not null default '';

-- 2) Update verify_room_code RPC so registration & room verification include class_teacher
drop function if exists public.verify_room_code(text);
create function public.verify_room_code(code_input text)
returns table (
  id uuid,
  room_name text,
  semester_badge text,
  secret_code text,
  university text,
  department text,
  section text,
  class_teacher text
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
    r.section,
    r.class_teacher
  from public.class_rooms r
  where upper(trim(r.secret_code)) = upper(trim(code_input))
  limit 1;
$$;

grant execute on function public.verify_room_code(text) to anon, authenticated;

-- 3) Replace legacy room-specific defaults on public.room_timetables
alter table public.room_timetables
  alter column batches set default '["B1","B2"]'::jsonb,
  alter column semester_label set default '';
