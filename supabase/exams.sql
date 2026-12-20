-- Rafiq: exam planning. The teacher alone sets the date, the time and the
-- room; the manager reads them and does not approve them.
--
-- Safe to run twice. Nothing here deletes data.

create table if not exists public.exams (
  id uuid primary key default gen_random_uuid(),
  module_id uuid not null references public.modules(id) on delete cascade,
  -- Which فوج sits the exam. Empty means the whole module.
  group_name text not null default '',
  exam_date date not null,
  start_time time not null,
  minutes int not null default 90,
  room text not null default '',
  note text not null default '',
  created_by uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now()
);

create index if not exists exams_module_idx on public.exams(module_id, exam_date);
create index if not exists exams_date_idx on public.exams(exam_date);

alter table public.exams enable row level security;

-- Who is asking, answered without reading another table's policy: a policy
-- that reads modules from inside a policy on exams would evaluate modules'
-- own rules, which is how the earlier tables ended up in a loop.
create or replace function public.is_module_teacher(mid uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.modules m where m.id = mid and m.teacher_id = auth.uid())
$$;

create or replace function public.am_module_student(mid uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from public.join_requests r
     where r.module_id = mid and r.profile_id = auth.uid() and r.status = 'approved'
  )
$$;

drop policy if exists exams_teacher on public.exams;
create policy exams_teacher on public.exams for all to authenticated
  using (public.is_module_teacher(module_id))
  with check (public.is_module_teacher(module_id));

-- A student reads the exams of the modules he was accepted into. He never
-- writes one.
drop policy if exists exams_student on public.exams;
create policy exams_student on public.exams for select to authenticated
  using (public.am_module_student(module_id));

-- The manager sees every exam and gates none of them.
drop policy if exists exams_admin on public.exams;
create policy exams_admin on public.exams for select to authenticated
  using (public.is_admin());

-- What is in place now.
select 'exams' as part, (select count(*) from public.exams) as rows
union all
select 'is_module_teacher', (select count(*) from pg_proc where proname = 'is_module_teacher')
union all
select 'am_module_student', (select count(*) from pg_proc where proname = 'am_module_student')
union all
select 'policies', (select count(*) from pg_policy where polrelid = 'public.exams'::regclass);
