-- Rafiq push, under our own names.
--
-- This project also carries another app's push functions: booking_push,
-- request_push, ride_departing_push, ride_full_push, and a push_to with the
-- same five arguments ours has. `create or replace` would therefore have
-- replaced THEIR push_to without a word, and their notifications would have
-- stopped. So nothing here is replaced: every function and trigger below is
-- named rafiq_*, sits beside theirs, and touches no name that already exists.
--
-- This file is definitions only. It runs no test, sends nothing, and cannot be
-- rolled back by a failing call later in the batch. Nothing here deletes a row.
--
-- Safe to run twice.

-- pg_net is what lets the database make the one HTTP call.
create extension if not exists pg_net;

-- Where the sender lives, and the shared word it expects. One row. Row level
-- security is on with no policy, so only the functions below can read it.
create table if not exists public.push_config (
  id int primary key default 1 check (id = 1),
  url text not null default '',
  secret text not null default ''
);
alter table public.push_config enable row level security;

-- The one way Rafiq sends. The database reads the account's device addresses
-- here and hands them to the function, so the function needs no database
-- access and no key to reach one.
create or replace function public.rafiq_push_to(
  p_uid uuid,
  p_title text,
  p_body text,
  p_kind text,
  p_data jsonb default '{}'::jsonb
) returns void
language plpgsql security definer set search_path = public as $$
declare
  cfg  public.push_config;
  toks text[];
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

revoke all on function public.rafiq_push_to(uuid, text, text, text, jsonb) from public, anon, authenticated;

-- 1. A student asks to join a module: the teacher hears about it.
create or replace function public.rafiq_on_join_request() returns trigger
language plpgsql security definer set search_path = public as $$
declare t uuid; mname text; who text;
begin
  select m.teacher_id, m.name into t, mname from public.modules m where m.id = new.module_id;
  select coalesce(nullif(trim(p.first_name || ' ' || p.last_name), ''), p.email, 'طالب')
    into who from public.profiles p where p.id = new.profile_id;
  perform public.rafiq_push_to(
    t,
    'طلب انضمام جديد',
    coalesce(who, 'طالب') || ' يطلب الانضمام إلى ' || coalesce(mname, 'المقياس'),
    'join_request',
    jsonb_build_object('module_id', new.module_id::text, 'request_id', new.id::text)
  );
  return new;
end $$;

drop trigger if exists rafiq_join_request_push on public.join_requests;
create trigger rafiq_join_request_push after insert on public.join_requests
  for each row execute function public.rafiq_on_join_request();

-- 2. The teacher approves it: the student hears about it.
create or replace function public.rafiq_on_join_decided() returns trigger
language plpgsql security definer set search_path = public as $$
declare mname text;
begin
  if new.status = 'approved' and coalesce(old.status, '') <> 'approved' then
    select m.name into mname from public.modules m where m.id = new.module_id;
    perform public.rafiq_push_to(
      new.profile_id,
      'تم قبول انضمامك',
      'قُبل طلبك في ' || coalesce(mname, 'المقياس') ||
        case when coalesce(new.group_final, '') <> '' then ' — ' || new.group_final else '' end,
      'join_approved',
      jsonb_build_object('module_id', new.module_id::text)
    );
  end if;
  return new;
end $$;

drop trigger if exists rafiq_join_decided_push on public.join_requests;
create trigger rafiq_join_decided_push after update on public.join_requests
  for each row execute function public.rafiq_on_join_decided();

-- 3. A mark moves: the student hears about it.
create or replace function public.rafiq_on_grade_changed() returns trigger
language plpgsql security definer set search_path = public as $$
declare pid uuid;
begin
  if new.research = old.research and new.exam1 = old.exam1 and new.exam2 = old.exam2
     and new.participation = old.participation and new.attendance = old.attendance then
    return new;
  end if;
  select s.profile_id into pid from public.students s where s.id = new.student_id;
  perform public.rafiq_push_to(
    pid,
    'تحديث في العلامات',
    'دخلت علامة جديدة في سجلّك.',
    'mark',
    jsonb_build_object('student_id', new.student_id::text)
  );
  return new;
end $$;

drop trigger if exists rafiq_grade_push on public.grades;
create trigger rafiq_grade_push after update on public.grades
  for each row execute function public.rafiq_on_grade_changed();

-- 4. An absence is recorded: the student hears about it.
create or replace function public.rafiq_on_absence() returns trigger
language plpgsql security definer set search_path = public as $$
declare pid uuid;
begin
  if new.state <> 'absent' then return new; end if;
  if tg_op = 'UPDATE' and old.state = 'absent' then return new; end if;
  select s.profile_id into pid from public.students s where s.id = new.student_id;
  perform public.rafiq_push_to(
    pid,
    'غياب مسجّل',
    'سُجّل غياب عليك في حصة اليوم.',
    'absence',
    jsonb_build_object('session_id', new.session_id::text)
  );
  return new;
end $$;

drop trigger if exists rafiq_absence_push on public.attendance;
create trigger rafiq_absence_push after insert or update on public.attendance
  for each row execute function public.rafiq_on_absence();

-- 5. The manager approves a teacher account: the teacher hears about it.
create or replace function public.rafiq_on_teacher_approved() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.approved and not coalesce(old.approved, false) then
    perform public.rafiq_push_to(
      new.id,
      'تم قبول حسابك',
      'حسابك في رفيق صار مفعّلاً. تقدر تدخل وتخدم.',
      'teacher_approved',
      '{}'::jsonb
    );
  end if;
  return new;
end $$;

drop trigger if exists rafiq_teacher_approved_push on public.profiles;
create trigger rafiq_teacher_approved_push after update on public.profiles
  for each row execute function public.rafiq_on_teacher_approved();

-- The test, under our name too, so the other app's self-test is untouched.
create or replace function public.rafiq_push_selftest()
returns text
language plpgsql security definer set search_path = public as $$
declare who uuid; cfg public.push_config;
begin
  select * into cfg from public.push_config where id = 1;
  if cfg.url = '' or cfg.secret = '' then return 'push_config is empty: set url and secret first'; end if;

  -- The account to prove the path with: whoever signed in on a phone most
  -- recently and has a live profile. The manager's account usually has no
  -- device, so sending there proved nothing.
  select d.teacher_id into who
    from public.devices d
    join public.profiles p on p.id = d.teacher_id
   where coalesce(d.token, '') <> ''
   order by d.updated_at desc
   limit 1;
  if who is null then
    select id into who from public.profiles where role = 'admin' order by created_at limit 1;
  end if;
  if who is null then return 'no account with a phone signed in, and no manager account'; end if;
  perform public.rafiq_push_to(who, 'رفيق', 'الإشعارات مربوطة. هذه رسالة تجربة من القاعدة.', 'selftest', '{}'::jsonb);
  return 'sent; run push_test.sql for the answer';
end $$;

revoke all on function public.rafiq_push_selftest() from public, anon, authenticated;

-- What is in place now: ours beside theirs, and neither one claiming the
-- other's name.
select p.proname                                   as function_name,
       pg_get_function_identity_arguments(p.oid)   as args,
       (p.prosrc ilike '%user_id%')                as uses_user_id,
       (p.prosrc ilike '%ride%')                   as uses_ride,
       (p.prosrc ilike '%teacher_id%')             as uses_teacher_id
  from pg_proc p
  join pg_namespace ns on ns.oid = p.pronamespace
 where ns.nspname = 'public'
   and (p.proname like '%push%' or p.proname like '%ride%')
 order by p.proname, 2;
