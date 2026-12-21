-- Rafiq: the proof that an approval lands on the row already on the roster.
--
-- Run it in the SQL editor as it is. It sets up a roster row and a join request
-- that write the same registration number two different ways, approves the
-- request through the function the app calls, prints what happened, and then
-- rolls everything back. Nothing is left behind: run it as often as you like.
--
-- Expected answer: what_it_did = linked, rows_for_that_number = 1,
-- rows_carrying_the_account = 1, requests_approved = 1.
--
-- The ids in it are the teacher's own module; if that module changes, replace
-- the two ids at the top.

begin;
select set_config('request.jwt.claims',
  '{"sub":"656521e0-380f-4261-adf8-c60bc522e900","role":"authenticated"}', true);

insert into public.students (teacher_id, module_id, reg_no, first_name, last_name, group_name)
values ('656521e0-380f-4261-adf8-c60bc522e900',
        '77752612-38a8-42a8-9b0f-524e4655a9dd',
        '2023/356', 'طالب', 'تجريبي', '1');

insert into public.join_requests (module_id, profile_id, reg_no, full_name, group_chosen)
values ('77752612-38a8-42a8-9b0f-524e4655a9dd',
        '656521e0-380f-4261-adf8-c60bc522e900',
        '2023 356', 'طالب تجريبي', '1');

create temp table t_action on commit drop as
select * from public.rafiq_approve_join(
  '77752612-38a8-42a8-9b0f-524e4655a9dd',
  '656521e0-380f-4261-adf8-c60bc522e900',
  '1');

select (select action from t_action) as what_it_did,
       (select count(*) from public.students
         where module_id = '77752612-38a8-42a8-9b0f-524e4655a9dd'
           and public.rafiq_reg_key(reg_no) = public.rafiq_reg_key('2023356')) as rows_for_that_number,
       (select count(*) from public.students
         where module_id = '77752612-38a8-42a8-9b0f-524e4655a9dd'
           and public.rafiq_reg_key(reg_no) = public.rafiq_reg_key('2023356')
           and profile_id is not null) as rows_carrying_the_account,
       (select count(*) from public.join_requests
         where module_id = '77752612-38a8-42a8-9b0f-524e4655a9dd' and status = 'approved') as requests_approved;

rollback;
