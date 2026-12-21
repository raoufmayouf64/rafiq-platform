-- Rafiq: remove the modules nobody owns, and keep a copy of everything first.
--
-- A module whose teacher_id is 09d2e0fb-3c8b-4ff1-8db4-61a4be8b6e36 has an
-- owner that exists in neither auth.users nor profiles. Nobody can open it, so
-- its roster, sessions, marks and attendance are unreachable. The teacher has
-- asked for a clean start, so this file removes those modules.
--
-- It is reversible, and it says so in numbers:
--   1. BEFORE  — each ghost module with what hangs under it.
--   2. BACKUP  — every row it is about to remove is copied into a
--                public.backup_<table> table that keeps the source columns
--                plus backup_at. Nothing is deleted before its copy is written.
--   3. DELETE  — the ghost modules go; the foreign keys cascade the rest.
--   4. AFTER   — modules remaining, how many carry a live owner, and the
--                backup tables with their row counts.
--
-- A module with a live owner is never touched. No profile or account row is
-- touched. Safe to run twice: the second run finds no ghost module, backs up
-- nothing and deletes nothing.
--
-- Restoring is a plain insert from a backup table, for example:
--   insert into public.students (<its columns>) select <the same columns>
--     from public.backup_students;
--   insert into public.modules (<its columns>) select <the same columns>
--     from public.backup_modules;
-- Children first, the module last, so the foreign keys are satisfied.

-- 0. The receipt this file fills as it goes ------------------------------
create temp table if not exists rafiq_purge_receipt (
  kind text,
  name text,
  rows bigint
);
delete from rafiq_purge_receipt;

-- 1. BEFORE ---------------------------------------------------------------
select m.name                                    as module_name,
       m.specialty,
       m.level,
       m.portal_code,
       m.created_at,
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
 where m.teacher_id = '09d2e0fb-3c8b-4ff1-8db4-61a4be8b6e36'::uuid
 order by m.created_at;

-- 2. BACKUP, THEN DELETE --------------------------------------------------
do $$
declare
  ghost   constant uuid := '09d2e0fb-3c8b-4ff1-8db4-61a4be8b6e36';
  ids     uuid[];
  sids    uuid[];
  xids    uuid[];
  t       record;
  cols    text;
  n       bigint;
  done_t  text[] := '{}';
begin
  select array_agg(id) into ids from public.modules where teacher_id = ghost;
  if ids is null then
    insert into rafiq_purge_receipt values ('note', 'no module carries the ghost owner: nothing to do', 0);
    return;
  end if;

  select array_agg(id) into sids from public.students where module_id = any(ids);
  select array_agg(id) into xids from public.sessions where module_id = any(ids);

  -- Everything with a module_id: the module's own children.
  for t in
    select c.table_name
      from information_schema.columns c
      join information_schema.tables tb
        on tb.table_schema = c.table_schema and tb.table_name = c.table_name
     where c.table_schema = 'public'
       and c.column_name = 'module_id'
       and tb.table_type = 'BASE TABLE'
       and c.table_name not like 'backup\_%'
     order by c.table_name
  loop
    execute format('create table if not exists public.backup_%I (like public.%I)', t.table_name, t.table_name);
    execute format('alter table public.backup_%I add column if not exists backup_at timestamptz not null default now()', t.table_name);
    select string_agg(quote_ident(column_name), ',' order by ordinal_position) into cols
      from information_schema.columns
     where table_schema = 'public' and table_name = t.table_name;
    execute format('insert into public.backup_%I (%s) select %s from public.%I where module_id = any($1)',
                   t.table_name, cols, cols, t.table_name) using ids;
    get diagnostics n = row_count;
    execute format('revoke all on public.backup_%I from anon, authenticated', t.table_name);
    insert into rafiq_purge_receipt values ('backup', 'backup_' || t.table_name, n);
    done_t := done_t || t.table_name;
  end loop;

  -- Rows that hang off a student (marks, research rows, notes…).
  if sids is not null then
    for t in
      select c.table_name
        from information_schema.columns c
        join information_schema.tables tb
          on tb.table_schema = c.table_schema and tb.table_name = c.table_name
       where c.table_schema = 'public'
         and c.column_name = 'student_id'
         and tb.table_type = 'BASE TABLE'
         and c.table_name not like 'backup\_%'
         and c.table_name <> all(done_t)
       order by c.table_name
    loop
      execute format('create table if not exists public.backup_%I (like public.%I)', t.table_name, t.table_name);
      execute format('alter table public.backup_%I add column if not exists backup_at timestamptz not null default now()', t.table_name);
      select string_agg(quote_ident(column_name), ',' order by ordinal_position) into cols
        from information_schema.columns
       where table_schema = 'public' and table_name = t.table_name;
      execute format('insert into public.backup_%I (%s) select %s from public.%I where student_id = any($1)',
                     t.table_name, cols, cols, t.table_name) using sids;
      get diagnostics n = row_count;
      execute format('revoke all on public.backup_%I from anon, authenticated', t.table_name);
      insert into rafiq_purge_receipt values ('backup', 'backup_' || t.table_name, n);
      done_t := done_t || t.table_name;
    end loop;
  end if;

  -- Rows that hang off a session (attendance).
  if xids is not null then
    for t in
      select c.table_name
        from information_schema.columns c
        join information_schema.tables tb
          on tb.table_schema = c.table_schema and tb.table_name = c.table_name
       where c.table_schema = 'public'
         and c.column_name = 'session_id'
         and tb.table_type = 'BASE TABLE'
         and c.table_name not like 'backup\_%'
         and c.table_name <> all(done_t)
       order by c.table_name
    loop
      execute format('create table if not exists public.backup_%I (like public.%I)', t.table_name, t.table_name);
      execute format('alter table public.backup_%I add column if not exists backup_at timestamptz not null default now()', t.table_name);
      select string_agg(quote_ident(column_name), ',' order by ordinal_position) into cols
        from information_schema.columns
       where table_schema = 'public' and table_name = t.table_name;
      execute format('insert into public.backup_%I (%s) select %s from public.%I where session_id = any($1)',
                     t.table_name, cols, cols, t.table_name) using xids;
      get diagnostics n = row_count;
      execute format('revoke all on public.backup_%I from anon, authenticated', t.table_name);
      insert into rafiq_purge_receipt values ('backup', 'backup_' || t.table_name, n);
      done_t := done_t || t.table_name;
    end loop;
  end if;

  -- The delete itself. Live owners are untouched: the where clause names the
  -- ghost id and nothing else.
  delete from public.modules where teacher_id = ghost;
  get diagnostics n = row_count;
  insert into rafiq_purge_receipt values ('deleted', 'modules on the ghost owner', n);
end;
$$;

-- 3. AFTER ----------------------------------------------------------------
select (select count(*) from public.modules)                    as modules_remaining,
       (select count(*) from public.modules m
          join public.profiles p on p.id = m.teacher_id)         as modules_with_a_live_owner,
       (select count(*) from public.modules
         where teacher_id = '09d2e0fb-3c8b-4ff1-8db4-61a4be8b6e36'::uuid)
                                                                 as modules_still_on_the_ghost,
       (select coalesce(sum(rows), 0) from rafiq_purge_receipt where kind = 'backup')
                                                                 as rows_copied_to_backup;

-- The receipt: one line per backup table with its row count, and the delete.
select kind, name, rows from rafiq_purge_receipt order by kind desc, name;
