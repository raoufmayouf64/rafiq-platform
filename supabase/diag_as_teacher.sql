-- Rafiq: the app's own request, run as the teacher, and rolled back.
--
-- The catalogue can look perfect and the request still fail, so this stops
-- inspecting the catalogue and reproduces what the app sends: the module
-- lookup by portal code, then the exams of that module in the order the
-- screen asks for. It runs inside a transaction that is rolled back at the
-- end, so nothing is written and nothing is left behind.
--
-- If a statement raises, that message is the real reason the screen fails.

begin;

set local role authenticated;
set local request.jwt.claims = '{"sub":"09d2e0fb-3c8b-4ff1-8db4-61a4be8b6e36","role":"authenticated"}';

-- Who the database thinks is asking.
select auth.uid() as asking_as, public.my_role() as role_it_sees, public.is_admin() as is_admin;

-- 1. The lookup the screen does first: the module by its portal code.
select id, name, portal_code, teacher_id, published
  from public.modules
 where portal_code = 'HSN-BS2B';

-- 2. The list itself, in the screen's own order.
select *
  from public.exams
 where module_id = (select id from public.modules where portal_code = 'HSN-BS2B')
 order by exam_date, start_time;

-- 3. The other two screens, for comparison: the log and the notes.
select count(*) as log_lines
  from public.change_log
 where module_id = (select id from public.modules where portal_code = 'HSN-BS2B');

select count(*) as notes
  from public.student_notes
 where module_id = (select id from public.modules where portal_code = 'HSN-BS2B');

-- 4. Whether the teacher may write one at all, without writing it.
select has_table_privilege('authenticated', 'public.exams', 'insert') as may_insert,
       public.is_module_teacher((select id from public.modules where portal_code = 'HSN-BS2B')) as is_this_module_his;

rollback;
