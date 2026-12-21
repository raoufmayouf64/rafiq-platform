-- Rafiq push: fix every push_to in one run.
--
-- Something else installed a push_to of its own: it reads an account column
-- that does not exist in our tables, so every call fails with 42703.
-- `create or replace` cannot remove it when its argument list differs, so it
-- sat beside ours and the self-test reached it.
--
-- This file removes every push_to in public whatever its arguments are, puts
-- ours back, re-creates the self-test, runs it, and prints one verdict table.
-- It touches function definitions only: no table, no row, no data.
--
-- Safe to run twice: the loop finds nothing the second time and the rest is
-- create-or-replace.

-- 1. Every push_to goes, whatever its signature ---------------------------
do $$
declare
  r record;
  n int := 0;
begin
  for r in
    select p.oid, pg_get_function_identity_arguments(p.oid) as args
      from pg_proc p
      join pg_namespace ns on ns.oid = p.pronamespace
     where ns.nspname = 'public'
       and p.proname = 'push_to'
  loop
    execute format('drop function public.push_to(%s)', r.args);
    n := n + 1;
    raise notice 'dropped public.push_to(%)', r.args;
  end loop;
  raise notice 'push_to overloads dropped: %', n;
end $$;

-- 2. Ours, exactly as it is in the repo ----------------------------------
create or replace function public.push_to(
  p_uid uuid,
  p_title text,
  p_body text,
  p_kind text,
  p_data jsonb default '{}'::jsonb
) returns void
language plpgsql security definer set search_path = public as $$
declare
  cfg   public.push_config;
  toks  text[];
begin
  if p_uid is null then return; end if;
  select * into cfg from public.push_config where id = 1;
  if cfg.url = '' or cfg.secret = '' then return; end if;

  select coalesce(array_agg(d.token), '{}'::text[]) into toks
    from public.devices d
   where d.teacher_id = p_uid
     and coalesce(d.token, '') <> '';

  perform net.http_post(
    url := cfg.url,
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'x-push-secret', cfg.secret
    ),
    body := jsonb_build_object(
      'to', p_uid,
      'title', p_title,
      'body', p_body,
      'kind', p_kind,
      'data', coalesce(p_data, '{}'::jsonb),
      'tokens', to_jsonb(coalesce(toks, '{}'::text[])),
      'secret', cfg.secret
    ),
    timeout_milliseconds := 5000
  );
end $$;

revoke all on function public.push_to(uuid, text, text, text, jsonb) from public, anon, authenticated;

-- 3. The self-test, ours ------------------------------------------------
create or replace function public.push_selftest()
returns text
language plpgsql security definer set search_path = public as $$
declare who uuid; cfg public.push_config;
begin
  select * into cfg from public.push_config where id = 1;
  if cfg.url = '' then return 'push_config is empty: set url and secret first'; end if;
  select id into who from public.profiles where role = 'admin' order by created_at limit 1;
  if who is null then return 'no manager account to send to'; end if;
  perform public.push_to(who, 'رفيق', 'الإشعارات مربوطة. هذه رسالة تجربة من القاعدة.', 'selftest', '{}'::jsonb);
  return 'sent; read net._http_response for the answer';
end $$;

revoke all on function public.push_selftest() from public, anon, authenticated;

-- 4. What the stray paste left behind (listed, not touched) --------------
select p.proname                                        as ride_function,
       pg_get_function_identity_arguments(p.oid)        as args,
       (p.prosrc ilike '%ride_requests%')               as mentions_ride_requests
  from pg_proc p
  join pg_namespace ns on ns.oid = p.pronamespace
 where ns.nspname = 'public'
   and p.proname ilike '%ride%'
 order by 1;

-- 5. Run the test, then give the sender a moment to answer ---------------
select public.push_selftest() as selftest;
select pg_sleep(3);

-- 6. One verdict table ---------------------------------------------------
select (select count(*)
          from pg_proc p
          join pg_namespace ns on ns.oid = p.pronamespace
         where ns.nspname = 'public' and p.proname = 'push_to')          as push_to_count,
       (select pg_get_function_identity_arguments(p.oid)
          from pg_proc p
          join pg_namespace ns on ns.oid = p.pronamespace
         where ns.nspname = 'public' and p.proname = 'push_to'
         limit 1)                                                        as push_to_args,
       (select url <> '' and secret <> ''
          from public.push_config where id = 1)                          as push_config_ready,
       (select count(*) from public.devices where coalesce(token, '') <> '')
                                                                         as devices_with_a_token,
       (select status_code from net._http_response order by id desc limit 1)
                                                                         as http_status,
       (select left(content, 160) from net._http_response order by id desc limit 1)
                                                                         as http_body;
