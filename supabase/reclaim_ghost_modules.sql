-- Rafiq: give back the modules nobody owns.
--
-- A module whose teacher_id is 09d2e0fb-3c8b-4ff1-8db4-61a4be8b6e36 has an
-- owner that exists in neither auth.users nor profiles. The app reads a
-- teacher's modules by his own id and the database refuses him the rest, so
-- that module and everything hanging under it — his roster, his sessions, the
-- marks — are unreachable from his account. That is what has been failing the
-- exams screen.
--
-- This file points those rows at the real teacher, found by his mailbox inside
-- the statement (the dot in his address is optional, so either spelling
-- matches). Nothing is matched by name and nothing is guessed.
--
-- Safe to run twice: the second run finds no module on the ghost owner and
-- changes nothing.
--
-- Four result sets: 1) each module before, with what hangs under it, 2) the
-- rows it changed, 3) each module after, 4) one plain verdict line.

-- 1. BEFORE -------------------------------------------------------------
with who as (
  select p.id,
         coalesce(nullif(au.email, ''), p.email) as email
    from public.profiles p
    left join auth.users au on au.id = p.id
   where lower(coalesce(nullif(au.email, ''), p.email))
         ~ '^abderrazzek\.?ghezal@univ-msila\.dz$'
   order by (lower(coalesce(nullif(au.email, ''), p.email))
             = 'abderrazzek.ghezal@univ-msila.dz') desc
   limit 1
)
select m.name                                    as module_name,
       m.specialty,
       m.level,
       m.portal_code,
       m.teacher_id                              as old_teacher_id,
       (select id from who)                      as new_teacher_id,
       (select email from who)                   as new_teacher_email,
       (select count(*) from public.students s where s.module_id = m.id)
                                                 as students,
       (select count(*) from public.sessions x where x.module_id = m.id)
                                                 as sessions,
       (select count(*) from public.grades g
          join public.students s on s.id = g.student_id
         where s.module_id = m.id)                as marks,
       (select count(*) from public.attendance a
          join public.sessions x on x.id = a.session_id
         where x.module_id = m.id)                as attendance_rows,
       ((select id from who) is not null)         as will_change
  from public.modules m
 where m.teacher_id = '09d2e0fb-3c8b-4ff1-8db4-61a4be8b6e36'::uuid
 order by m.created_at;

-- 2. THE CHANGE (the rows that moved, or none) ---------------------------
with who as (
  select p.id,
         coalesce(nullif(au.email, ''), p.email) as email
    from public.profiles p
    left join auth.users au on au.id = p.id
   where lower(coalesce(nullif(au.email, ''), p.email))
         ~ '^abderrazzek\.?ghezal@univ-msila\.dz$'
   order by (lower(coalesce(nullif(au.email, ''), p.email))
             = 'abderrazzek.ghezal@univ-msila.dz') desc
   limit 1
)
update public.modules m
   set teacher_id = who.id,
       updated_at = now()
  from who
 where m.teacher_id = '09d2e0fb-3c8b-4ff1-8db4-61a4be8b6e36'::uuid
returning m.name                        as module_name,
          '09d2e0fb-3c8b-4ff1-8db4-61a4be8b6e36'::uuid as old_teacher_id,
          m.teacher_id                  as new_teacher_id,
          who.email                     as new_teacher_email,
          exists (select 1 from public.profiles p where p.id = m.teacher_id)
                                        as new_owner_is_a_real_profile;

-- 3. AFTER ---------------------------------------------------------------
select m.name                                    as module_name,
       m.specialty,
       m.level,
       m.portal_code,
       m.teacher_id                              as teacher_id_now,
       (select p.email from public.profiles p where p.id = m.teacher_id)
                                                 as owner_email,
       (select p.role from public.profiles p where p.id = m.teacher_id)
                                                 as owner_role,
       (select count(*) from public.students s where s.module_id = m.id)
                                                 as students,
       (select count(*) from public.sessions x where x.module_id = m.id)
                                                 as sessions,
       (select count(*) from public.grades g
          join public.students s on s.id = g.student_id
         where s.module_id = m.id)                as marks,
       (select count(*) from public.attendance a
          join public.sessions x on x.id = a.session_id
         where x.module_id = m.id)                as attendance_rows
  from public.modules m
 where (select p.email from public.profiles p where p.id = m.teacher_id)
       ~* '^abderrazzek\.?ghezal@univ-msila\.dz$'
 order by m.created_at;

-- 4. ONE VERDICT ---------------------------------------------------------
-- Said in words, so a silent no-op is never mistaken for a fix.
with who as (
  select p.id
    from public.profiles p
    left join auth.users au on au.id = p.id
   where lower(coalesce(nullif(au.email, ''), p.email))
         ~ '^abderrazzek\.?ghezal@univ-msila\.dz$'
   limit 1
),
left_on_ghost as (
  select count(*) as n
    from public.modules
   where teacher_id = '09d2e0fb-3c8b-4ff1-8db4-61a4be8b6e36'::uuid
)
select case
         when (select count(*) from who) = 0
           then 'no profile with that mailbox: nothing was changed'
         when (select n from left_on_ghost) > 0
           then 'still on the ghost owner: the change did not run'
         else 'done: no module carries the ghost owner any more'
       end as verdict;
