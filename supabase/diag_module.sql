-- Rafiq: read-only diagnosis. This changes nothing; it only prints rows.
--
-- Run it in the Supabase SQL editor when a teacher screen is empty or says it
-- failed, and send the result back. Each block answers one question.

-- 1. The module he has open: is it attached to an account at all?
select m.name,
       m.portal_code,
       m.teacher_id,
       (m.teacher_id is null) as module_has_no_teacher,
       p.id as manager_profile,
       p.email,
       (m.teacher_id = p.id) as module_is_his,
       (select count(*) from public.exams e where e.module_id = m.id) as exams_rows,
       (select count(*) from public.change_log c where c.module_id = m.id) as log_rows,
       (select count(*) from public.student_notes n where n.module_id = m.id) as notes_rows
  from public.modules m
  left join public.profiles p on p.role = 'admin'
 order by m.name;

-- 2. The two tables that behave differently for him, compared on the two
--    things that can differ: the privilege to read, and the policies.
select 'exams' as tbl,
       has_table_privilege('authenticated', 'public.exams', 'select') as signed_in_may_read,
       (select count(*) from pg_policy where polrelid = 'public.exams'::regclass) as policies,
       (select count(*) from information_schema.columns
         where table_schema = 'public' and table_name = 'exams') as columns
union all
select 'change_log',
       has_table_privilege('authenticated', 'public.change_log', 'select'),
       (select count(*) from pg_policy where polrelid = 'public.change_log'::regclass),
       (select count(*) from information_schema.columns
         where table_schema = 'public' and table_name = 'change_log');

-- 3. Every policy on those two tables, in words, so a missing one is visible.
select tablename, policyname, cmd, qual
  from pg_policies
 where schemaname = 'public' and tablename in ('exams', 'change_log', 'student_notes')
 order by tablename, policyname;
