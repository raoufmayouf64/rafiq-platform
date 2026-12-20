-- Rafiq: a note the teacher leaves on a mark or on an absence, which the
-- student then reads.
--
-- Safe to run twice. Nothing here deletes data.

create table if not exists public.student_notes (
  id uuid primary key default gen_random_uuid(),
  module_id uuid not null references public.modules(id) on delete cascade,
  student_id uuid not null references public.students(id) on delete cascade,
  -- The session an absence note belongs to. Null on a note about a mark.
  session_id uuid references public.sessions(id) on delete set null,
  kind text not null default 'mark' check (kind in ('mark', 'absence')),
  body text not null default '',
  author uuid not null references public.profiles(id) on delete cascade,
  at timestamptz not null default now()
);

create index if not exists student_notes_student_idx on public.student_notes(student_id, at desc);
create index if not exists student_notes_module_idx on public.student_notes(module_id, at desc);

alter table public.student_notes enable row level security;

-- The module's teacher writes and reads the notes of his own students.
drop policy if exists notes_teacher on public.student_notes;
create policy notes_teacher on public.student_notes for all to authenticated
  using (public.is_module_teacher(module_id))
  with check (public.is_module_teacher(module_id));

-- A student reads the notes about himself and never writes one.
drop policy if exists notes_student on public.student_notes;
create policy notes_student on public.student_notes for select to authenticated
  using (exists (select 1 from public.students s where s.id = student_notes.student_id and s.profile_id = auth.uid()));

-- The manager reads every note, and gates none.
drop policy if exists notes_admin on public.student_notes;
create policy notes_admin on public.student_notes for select to authenticated
  using (public.is_admin());

select 'student_notes' as part, (select count(*) from public.student_notes) as rows
union all
select 'policies', (select count(*) from pg_policy where polrelid = 'public.student_notes'::regclass);
