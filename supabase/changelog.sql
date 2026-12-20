-- Rafiq: the change log. What changed, on which student, by whom, and when.
--
-- The rows are written by the database itself, from triggers, so a change
-- cannot happen without being recorded: the app never writes here, and nobody
-- signed in can delete a line. The teacher reads his own module's log; the
-- manager reads every line.
--
-- Safe to run twice. Nothing here deletes data.

create table if not exists public.change_log (
  id bigserial primary key,
  module_id uuid references public.modules(id) on delete cascade,
  table_name text not null default '',
  row_id text not null default '',
  action text not null default '',
  summary text not null default '',
  actor uuid,
  at timestamptz not null default now()
);

create index if not exists change_log_module_idx on public.change_log(module_id, at desc);
create index if not exists change_log_at_idx on public.change_log(at desc);

alter table public.change_log enable row level security;

drop policy if exists change_log_teacher on public.change_log;
create policy change_log_teacher on public.change_log for select to authenticated
  using (public.is_module_teacher(module_id));

drop policy if exists change_log_admin on public.change_log;
create policy change_log_admin on public.change_log for select to authenticated
  using (public.is_admin());

-- Nobody writes a log line by hand: the triggers below do, as the definer.
revoke insert, update, delete on public.change_log from authenticated, anon;

-- The one function every trigger calls. A failure here must never undo the
-- change it was describing, so it swallows its own errors.
create or replace function public.log_change(
  p_module uuid,
  p_table text,
  p_row text,
  p_action text,
  p_summary text
) returns void
language plpgsql security definer set search_path = public as $$
begin
  insert into public.change_log (module_id, table_name, row_id, action, summary, actor)
  values (p_module, p_table, p_row, p_action, left(coalesce(p_summary, ''), 300), auth.uid());
exception when others then
  null;
end $$;

revoke all on function public.log_change(uuid, text, text, text, text) from public, anon, authenticated;

-- A mark moves.
create or replace function public.log_grade() returns trigger
language plpgsql security definer set search_path = public as $$
declare who text; mid uuid;
begin
  select trim(coalesce(s.last_name, '') || ' ' || coalesce(s.first_name, '')), s.teacher_id
    into who, mid
    from public.students s where s.id = new.student_id;
  perform public.log_change(
    mid, 'grades', new.student_id::text,
    case when tg_op = 'INSERT' then 'insert' else 'update' end,
    'علامات ' || coalesce(nullif(who, ''), 'طالب') || ': بحوث ' || new.research ||
    ' · امتحان 1 ' || new.exam1 || ' · امتحان 2 ' || new.exam2 ||
    ' · مشاركة ' || new.participation
  );
  return new;
end $$;

drop trigger if exists grade_log on public.grades;
create trigger grade_log after insert or update on public.grades
  for each row execute function public.log_grade();

-- An attendance state changes.
create or replace function public.log_attendance() returns trigger
language plpgsql security definer set search_path = public as $$
declare who text; mid uuid;
begin
  if tg_op = 'UPDATE' and new.state = old.state then return new; end if;
  select trim(coalesce(s.last_name, '') || ' ' || coalesce(s.first_name, '')), s.teacher_id
    into who, mid
    from public.students s where s.id = new.student_id;
  perform public.log_change(
    mid, 'attendance', new.student_id::text || '/' || new.session_id::text,
    case when tg_op = 'INSERT' then 'insert' else 'update' end,
    'حضور ' || coalesce(nullif(who, ''), 'طالب') || ': ' ||
    case new.state
      when 'present' then 'حاضر'
      when 'absent' then 'غائب'
      when 'late' then 'متأخر'
      when 'excused' then 'غياب مبرر'
      when 'dropped' then 'منقطع'
      else new.state
    end
  );
  return new;
end $$;

drop trigger if exists attendance_log on public.attendance;
create trigger attendance_log after insert or update on public.attendance
  for each row execute function public.log_attendance();

-- A student is added or removed from the roster.
create or replace function public.log_student() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'DELETE' then
    perform public.log_change(old.teacher_id, 'students', old.id::text, 'delete',
      'حذف الطالب ' || trim(coalesce(old.last_name, '') || ' ' || coalesce(old.first_name, '')));
    return old;
  end if;
  perform public.log_change(new.teacher_id, 'students', new.id::text,
    case when tg_op = 'INSERT' then 'insert' else 'update' end,
    (case when tg_op = 'INSERT' then 'إضافة الطالب ' else 'تعديل الطالب ' end) ||
    trim(coalesce(new.last_name, '') || ' ' || coalesce(new.first_name, '')) ||
    case when coalesce(new.group_name, '') <> '' then ' — ' || new.group_name else '' end);
  return new;
end $$;

drop trigger if exists student_log on public.students;
create trigger student_log after insert or update or delete on public.students
  for each row execute function public.log_student();

-- An exam is set, moved or removed.
create or replace function public.log_exam() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'DELETE' then
    perform public.log_change(old.module_id, 'exams', old.id::text, 'delete',
      'حذف امتحان ' || old.exam_date || ' ' || old.start_time);
    return old;
  end if;
  perform public.log_change(new.module_id, 'exams', new.id::text,
    case when tg_op = 'INSERT' then 'insert' else 'update' end,
    (case when tg_op = 'INSERT' then 'برمجة امتحان ' else 'تعديل امتحان ' end) ||
    new.exam_date || ' ' || new.start_time ||
    case when coalesce(new.room, '') <> '' then ' — ' || new.room else '' end);
  return new;
end $$;

drop trigger if exists exam_log on public.exams;
create trigger exam_log after insert or update or delete on public.exams
  for each row execute function public.log_exam();

select 'change_log' as part, (select count(*) from public.change_log) as rows
union all
select 'triggers', (select count(*) from pg_trigger where tgname in
  ('grade_log','attendance_log','student_log','exam_log'));
