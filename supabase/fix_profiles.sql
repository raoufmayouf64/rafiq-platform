-- Rafiq: every account gets the profile the app reads.
--
-- A sign-up creates a profile through a trigger on auth.users. An account that
-- arrived another way — created by hand in the dashboard, imported, or signed
-- up before the trigger existed — has no profile row, and without one the app
-- cannot tell what it is: my_role() answers nothing, every policy that asks
-- «is this module yours» says no, and the screens come up empty while the
-- database looks perfectly healthy.
--
-- Additive, safe to run twice, and it deletes nothing: it only inserts the
-- profile rows that are missing, using what the account itself carries.

insert into public.profiles (id, email, role, first_name, last_name, approved)
select u.id,
       coalesce(u.email, ''),
       case
         when lower(coalesce(u.email, '')) = 'abderrazzek.ghezal@univ-msila.dz' then 'admin'
         when coalesce(u.raw_user_meta_data->>'role', '') in ('teacher', 'student', 'admin')
           then u.raw_user_meta_data->>'role'
         else 'student'
       end,
       coalesce(u.raw_user_meta_data->>'first', ''),
       coalesce(u.raw_user_meta_data->>'last', ''),
       lower(coalesce(u.email, '')) = 'abderrazzek.ghezal@univ-msila.dz'
  from auth.users u
  left join public.profiles p on p.id = u.id
 where p.id is null
on conflict (id) do nothing;

-- What is still missing, after the insert.
select count(*) as accounts_still_without_a_profile
  from auth.users u
 where not exists (select 1 from public.profiles p where p.id = u.id);

select p.id, p.email, p.role, p.approved
  from public.profiles p
 order by case p.role when 'admin' then 0 when 'teacher' then 1 else 2 end, p.email;
