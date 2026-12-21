-- Rafiq: the role is the server's, not the login switch's.
--
-- Two holes closed here.
--
-- 1. Teacher-only rows were keyed on ownership only: `teacher_id = auth.uid()`.
--    Any signed-in account could therefore create a module of its own and
--    become "the teacher" of it, and could write students, sessions, marks and
--    group locks under its own id. Ownership is not a role. Every one of those
--    policies now also requires the profile's role to be teacher (or admin).
--
-- 2. A teacher account must carry a university mailbox. The app checks it too,
--    but the database is what decides: a profile with role 'teacher' whose
--    address is not on the university's domain is refused, whatever writes it.
--
-- The university's own domain is univ-msila.dz, and subdomains of it are
-- accepted (a faculty or institute mailbox), so nothing real is locked out.
-- Safe to run twice.

-- Who is what -------------------------------------------------------------
create or replace function public.is_teacher()
returns boolean language sql stable security definer set search_path = public as $$
  select public.my_role() in ('teacher', 'admin');
$$;

create or replace function public.is_university_email(p text)
returns boolean language sql immutable as $$
  select lower(coalesce(p, '')) ~ '^[^@[:space:]]+@([a-z0-9-]+\.)*univ-msila\.dz$';
$$;

grant execute on function public.is_teacher() to authenticated;
grant execute on function public.is_university_email(text) to authenticated;

-- Teacher-only rows now require the role ----------------------------------
drop policy if exists modules_teacher on public.modules;
create policy modules_teacher on public.modules for all to authenticated
  using (teacher_id = auth.uid() and public.is_teacher())
  with check (teacher_id = auth.uid() and public.is_teacher());

drop policy if exists students_owner on public.students;
create policy students_owner on public.students for all to authenticated
  using (teacher_id = auth.uid() and public.is_teacher())
  with check (teacher_id = auth.uid() and public.is_teacher());

drop policy if exists sessions_owner on public.sessions;
create policy sessions_owner on public.sessions for all to authenticated
  using (teacher_id = auth.uid() and public.is_teacher())
  with check (teacher_id = auth.uid() and public.is_teacher());

drop policy if exists grades_owner on public.grades;
create policy grades_owner on public.grades for all to authenticated
  using (teacher_id = auth.uid() and public.is_teacher())
  with check (teacher_id = auth.uid() and public.is_teacher());

drop policy if exists section_locks_mine on public.section_locks;
create policy section_locks_mine on public.section_locks for insert to authenticated
  with check (teacher_id = auth.uid() and public.is_teacher());

drop policy if exists section_locks_drop on public.section_locks;
create policy section_locks_drop on public.section_locks for delete to authenticated
  using (teacher_id = auth.uid() and public.is_teacher());

-- A teacher account needs a university mailbox ----------------------------
create or replace function public.profiles_teacher_domain()
returns trigger language plpgsql security definer set search_path = public as $$
declare mail text;
begin
  if new.role <> 'teacher' then return new; end if;
  mail := coalesce(nullif(new.email, ''), (select u.email from auth.users u where u.id = new.id), '');
  if not public.is_university_email(mail) then
    raise exception using
      message = 'HIS_TEACHER_NEEDS_UNIVERSITY_EMAIL',
      detail  = 'حساب الأستاذ يتطلب بريداً جامعياً على نطاق univ-msila.dz',
      hint    = mail;
  end if;
  return new;
end $$;

drop trigger if exists profiles_teacher_domain on public.profiles;
create trigger profiles_teacher_domain
  before insert or update of role, email on public.profiles
  for each row execute function public.profiles_teacher_domain();

select policyname, cmd from pg_policies
 where schemaname='public' and tablename in ('modules','students','sessions','grades','section_locks')
 order by tablename, policyname;
