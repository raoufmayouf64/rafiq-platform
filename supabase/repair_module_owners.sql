-- Rafiq: attach every orphaned module to its teacher, once, for all of them.
--
-- One statement over the whole table, never one module at a time. A module is
-- matched to a profile by what the module already carries about its teacher:
-- the name on the module (prof_name) against the profile's name, or against
-- its mailbox, or against the part before the @. A module it cannot match is
-- left exactly as it was and printed, never guessed at.
--
-- Safe to run twice: the second run finds nothing to do and changes nothing.

create temp table if not exists rafiq_owners (
  module_id uuid,
  module_name text,
  prof_name text,
  profile_id uuid
);
delete from rafiq_owners;

-- 1. The modules whose owner is missing or points at nothing, and the profile
--    each one can be matched to.
insert into rafiq_owners (module_id, module_name, prof_name, profile_id)
select m.id,
       m.name,
       m.prof_name,
       (
         select p.id
           from public.profiles p
          where p.role in ('teacher', 'admin')
            and trim(coalesce(m.prof_name, '')) <> ''
            and (
              upper(trim(coalesce(p.first_name, '') || ' ' || coalesce(p.last_name, ''))) = upper(trim(m.prof_name))
              or upper(trim(p.email)) = upper(trim(m.prof_name))
              or upper(split_part(p.email, '@', 1)) = upper(trim(m.prof_name))
            )
          order by case when p.role = 'teacher' then 0 else 1 end
          limit 1
       )
  from public.modules m
 where m.teacher_id is null
    or not exists (select 1 from public.profiles p where p.id = m.teacher_id);

-- 2. The repair itself: one update, every matched module at once.
update public.modules m
   set teacher_id = o.profile_id
  from rafiq_owners o
 where o.module_id = m.id
   and o.profile_id is not null;

-- 3. What was changed, named row by row.
select o.module_name as module_changed,
       o.prof_name as name_on_the_module,
       o.profile_id as attached_to,
       p.email as attached_to_mail
  from rafiq_owners o
  left join public.profiles p on p.id = o.profile_id
 where o.profile_id is not null
 order by o.module_name;

-- 4. What could not be matched, so nothing is skipped silently. These are the
--    ones that need a person to say who teaches them, and the manager screen
--    below is where that will happen from now on.
select o.module_name as module_left_alone,
       o.prof_name as name_on_the_module,
       'no profile matches the name or mailbox on the module' as why
  from rafiq_owners o
 where o.profile_id is null
 order by o.module_name;

-- 5. The state afterwards: every module, its owner, and whether that owner is
--    a real account.
select m.name, m.portal_code, m.teacher_id, p.email as owner_mail
  from public.modules m
  left join public.profiles p on p.id = m.teacher_id
 order by m.name;
