-- Rafiq: give HSN-BS2B back to its teacher.
--
-- The module's teacher_id points at 09d2e0fb-…, which exists in neither
-- auth.users nor profiles: the row's owner is a uuid nobody owns, so every
-- definer helper that asks "who is this teacher" answers null and the exams
-- screen fails for the real teacher.
--
-- This file does one thing, on one module, matched by portal_code, and finds
-- the teacher by his mailbox inside the statement (the dot in his address is
-- optional, so either spelling matches). It never guesses a uuid.
--
-- Safe to run twice: the update only fires when the module's current owner is
-- not a live profile. After the first run the owner is live, so the second run
-- finds nothing to do and changes nothing.
--
-- Three result sets: 1) the module before, 2) the row it changed (empty when
-- nothing needed changing), 3) the module after. Nothing else is touched.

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
select m.name                                   as module_name,
       m.portal_code,
       m.teacher_id                             as old_teacher_id,
       (select p.email from public.profiles p where p.id = m.teacher_id)
                                                as old_owner_email,
       exists (select 1 from public.profiles p where p.id = m.teacher_id)
                                                as old_owner_is_a_real_profile,
       (select id from who)                     as teacher_found_by_email,
       (select email from who)                  as teacher_email_used,
       (exists (select 1 from public.profiles p where p.id = m.teacher_id)
        or (select id from who) is null)        as nothing_will_change
  from public.modules m
 where m.portal_code = 'HSN-BS2B';

-- 2. THE CHANGE (one row, or none) --------------------------------------
with who as (
  select p.id
    from public.profiles p
    left join auth.users au on au.id = p.id
   where lower(coalesce(nullif(au.email, ''), p.email))
         ~ '^abderrazzek\.?ghezal@univ-msila\.dz$'
   order by (lower(coalesce(nullif(au.email, ''), p.email))
             = 'abderrazzek.ghezal@univ-msila.dz') desc
   limit 1
),
target as (
  select m.id, m.teacher_id
    from public.modules m
   where m.portal_code = 'HSN-BS2B'
)
update public.modules m
   set teacher_id = who.id,
       updated_at = now()
  from target, who
 where m.id = target.id
   and who.id is distinct from target.teacher_id
   and not exists (select 1 from public.profiles p where p.id = target.teacher_id)
returning m.name                        as module_name,
          target.teacher_id             as old_teacher_id,
          m.teacher_id                  as new_teacher_id,
          exists (select 1 from public.profiles p where p.id = m.teacher_id)
                                        as new_owner_is_a_real_profile,
          (select p.email from public.profiles p where p.id = m.teacher_id)
                                        as new_owner_email;

-- 3. AFTER --------------------------------------------------------------
select m.name                                   as module_name,
       m.portal_code,
       m.teacher_id                             as teacher_id_now,
       (select p.email from public.profiles p where p.id = m.teacher_id)
                                                as owner_email,
       exists (select 1 from public.profiles p where p.id = m.teacher_id)
                                                as owner_is_a_real_profile,
       (select p.role from public.profiles p where p.id = m.teacher_id)
                                                as owner_role,
       (select count(*) from public.modules x where x.teacher_id = m.teacher_id)
                                                as modules_this_owner_has
  from public.modules m
 where m.portal_code = 'HSN-BS2B';
