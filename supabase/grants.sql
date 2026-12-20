-- Rafiq: the table privileges the new tables never got.
--
-- Row level security narrows what a grant allows; it does not replace the
-- grant. A table created from the SQL editor arrives with RLS on and its
-- policies in place but without the privilege for signed-in users, so every
-- query is refused before a single policy is consulted. That is what made the
-- exams screen fail and the change log look merely empty: both were refused
-- the same way.
--
-- Additive, safe to run twice, and it changes no data.

-- 1. Every table in public that has row level security on but no read
--    privilege for signed-in users gets one. RLS stays on, so the policies
--    still decide which rows each person sees; this only lets them ask.
do $$
declare t record;
begin
  for t in
    select c.oid, c.relname
      from pg_class c
      join pg_namespace n on n.oid = c.relnamespace
     where n.nspname = 'public'
       and c.relkind = 'r'
       and c.relrowsecurity
       and not has_table_privilege('authenticated', c.oid, 'select')
  loop
    execute format('grant select on public.%I to authenticated', t.relname);
  end loop;
end $$;

-- 2. The two tables the app writes itself.
grant select, insert, update, delete on public.exams to authenticated;
grant select, insert, update, delete on public.student_notes to authenticated;

-- 3. The change log is written by triggers, as the definer, and by nobody
--    else. Signed-in users may read it and may not write, edit or delete a
--    line: that is the whole point of a log that cannot be doctored.
grant select on public.change_log to authenticated;
revoke insert, update, delete on public.change_log from authenticated, anon;

-- 4. The server's own role, for the sender and the functions.
grant select on public.exams, public.change_log, public.student_notes to service_role;

-- 5. What is true now, table by table: one screenshot answers the question.
select c.relname as tbl,
       c.relrowsecurity as rls_on,
       has_table_privilege('authenticated', c.oid, 'select') as signed_in_may_read,
       (select count(*) from pg_policy p where p.polrelid = c.oid) as policies
  from pg_class c
  join pg_namespace n on n.oid = c.relnamespace
 where n.nspname = 'public' and c.relkind = 'r'
 order by 3, 1;
