-- Rafiq push: the test, on its own, so nothing can undo the definitions.
--
-- Run this after push_rafiq.sql. It calls our self-test inside a guarded block:
-- if anything throws, the message is caught and printed instead of rolling back
-- the batch, so a failing send never takes the functions with it.
--
-- Read-only apart from the one notification it sends to the manager's own phone.

do $$
declare r text;
begin
  begin
    r := public.rafiq_push_selftest();
  exception when others then
    r := 'error: ' || sqlerrm;
  end;
  raise notice 'self-test: %', r;
end $$;

-- The self-test's own answer, as a row rather than a notice.
select case
         when to_regprocedure('public.rafiq_push_selftest()') is null
           then 'rafiq_push_selftest is missing: run push_rafiq.sql first'
         else 'self-test called; see the row below'
       end as state;

-- Give the sender a moment to answer, then show the answer itself.
select pg_sleep(3);

select (select count(*) from public.devices where coalesce(token, '') <> '') as devices_with_a_token,
       (select url <> '' and secret <> '' from public.push_config where id = 1) as push_config_ready,
       (select status_code from net._http_response order by id desc limit 1)    as http_status,
       (select left(content, 200) from net._http_response order by id desc limit 1) as http_body;
