-- Rafiq: the modules, their owners, and the code that did not match.
--
-- Read-only. The last block is an update, commented out on purpose: a module
-- attached to the wrong person is a data change nobody should run by accident.

-- 1. Every module, and whether the account it points at exists at all.
select m.id,
       m.name,
       m.portal_code,
       m.teacher_id,
       m.published,
       exists (select 1 from public.profiles p where p.id = m.teacher_id) as teacher_in_profiles,
       exists (select 1 from auth.users u where u.id = m.teacher_id) as teacher_in_auth
  from public.modules m
 order by m.name;

-- 2. Every profile, so the right teacher can be named by id.
select p.id, p.email, p.role, p.approved
  from public.profiles p
 order by case p.role when 'admin' then 0 when 'teacher' then 1 else 2 end, p.email;

-- 3. The module in question, by code and by name, with the code as stored.
--    upper(trim(...)) is what shows a stray space or a lower-case letter:
--    if this block finds the row and the exact comparison did not, the code
--    is stored differently from the way it was typed into the diagnostic.
select m.id,
       m.name,
       m.portal_code,
       '[' || m.portal_code || ']' as code_in_brackets,
       length(m.portal_code) as code_length,
       m.teacher_id,
       m.published
  from public.modules m
 where upper(trim(m.portal_code)) = 'HSN-BS2B'
    or m.portal_code ilike '%HSN%'
    or m.name ilike '%HSN%';

-- 4. Why a module can point at an account that does not exist: whether the
--    column carries a foreign key at all. A table created before the key was
--    added keeps its old shape, because «create table if not exists» does not
--    alter an existing table.
select conname, pg_get_constraintdef(oid) as definition
  from pg_constraint
 where conrelid = 'public.modules'::regclass
 order by conname;

-- 5. THE REPAIR, commented out. Replace both placeholders from block 1 and
--    block 2 — the module's id, and the id of the profile that really teaches
--    it — then run it deliberately. It changes one column on one row.
--
-- update public.modules
--    set teacher_id = '<profile id from block 2>'
--  where id = '<module id from block 1>';
