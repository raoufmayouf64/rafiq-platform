-- Rafiq: who the accounts are, and whether each one has a profile.
--
-- Read-only. It prints the accounts on both sides of the join, so an account
-- that exists in one table and not the other is visible at a glance, then
-- counts the rows that point at an account that is not there.

-- 1. auth.users beside public.profiles, joined on the id that should match.
select coalesce(u.id, p.id) as id,
       u.email as auth_email,
       p.email as profile_email,
       p.role,
       p.approved,
       (u.id is not null) as has_auth_user,
       (p.id is not null) as has_profile,
       u.created_at
  from auth.users u
  full outer join public.profiles p on p.id = u.id
 order by (p.id is null) desc, (u.id is null) desc, u.created_at;

-- 2. What the policies read, for the teacher whose module is HSN-BS2B.
select '09d2e0fb-3c8b-4ff1-8db4-61a4be8b6e36'::uuid as the_teacher,
       (select count(*) from auth.users where id = '09d2e0fb-3c8b-4ff1-8db4-61a4be8b6e36') as in_auth,
       (select count(*) from public.profiles where id = '09d2e0fb-3c8b-4ff1-8db4-61a4be8b6e36') as in_profiles,
       (select role from public.profiles where id = '09d2e0fb-3c8b-4ff1-8db4-61a4be8b6e36') as role;

-- 3. Rows that point at an account that is not there.
select 'modules.teacher_id' as pointing_from,
       count(*) as rows_pointing_at_nothing
  from public.modules m
 where m.teacher_id is not null
   and not exists (select 1 from auth.users u where u.id = m.teacher_id)
union all
select 'join_requests.profile_id',
       count(*)
  from public.join_requests r
 where not exists (select 1 from auth.users u where u.id = r.profile_id)
union all
select 'student_notes.author',
       count(*)
  from public.student_notes n
 where not exists (select 1 from auth.users u where u.id = n.author)
union all
select 'profiles without an auth user',
       count(*)
  from public.profiles p
 where not exists (select 1 from auth.users u where u.id = p.id);

-- 4. The module he has open, with its owner, as the editor sees it.
select id, name, portal_code, teacher_id, published
  from public.modules
 where portal_code = 'HSN-BS2B';
