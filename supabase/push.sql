-- SUPERSEDED in a shared project: this file creates public.push_to, and this
-- project also carries another app whose push_to has the same signature, so
-- running this would replace theirs silently. Use supabase/push_rafiq.sql,
-- which names everything rafiq_* and leaves theirs alone.
--
-- Rafiq: the four notifications he asked for, sent from the database.
--
-- A notification is a row of public.devices (the phone's address, written by
-- the app at sign-in) and one call to the push function, which holds the only
-- credential that can send. Nothing here is trusted from the app: every event
-- below is a table change, so a phone that lies cannot invent a notification.
--
-- Safe to run twice. Nothing here deletes data.

-- pg_net is what lets the database make the one HTTP call. Supabase ships it.
create extension if not exists pg_net;

-- Where the sender lives, and the shared word it expects. One row. Row level
-- security is on with no policy at all, so only the definer functions below
-- can read it: the app can neither see the word nor write it.
create table if not exists public.push_config (
  id int primary key default 1 check (id = 1),
  url text not null default '',
  secret text not null default ''
);
alter table public.push_config enable row level security;

-- Two things only: where the sender lives, and the word it expects. The
-- sender's own Google credential is never here: it is a function secret, set
-- once in the dashboard and never written to a table or a message.
--   update public.push_config
--      set url = 'https://gwhdomxemowxefaviiog.supabase.co/functions/v1/push',
--          secret = '<the same word you set as PUSH_SECRET>'
--    where id = 1;

-- The one way to send. Fire and forget: pg_net queues the call, so a slow
-- sender never holds up the save that caused it.
--
-- The database does the reading and the function does the sending: the phone
-- addresses come from public.devices here, and the shared word travels in the
-- body as well as the header, so the function needs no database access and no
-- key to reach one.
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

-- 1. A student asks to join a module: the teacher hears about it.
create or replace function public.on_join_request() returns trigger
language plpgsql security definer set search_path = public as $$
declare t uuid; mname text; who text;
begin
  select m.teacher_id, m.name into t, mname from public.modules m where m.id = new.module_id;
  select coalesce(nullif(trim(p.first_name || ' ' || p.last_name), ''), p.email, 'طالب')
    into who from public.profiles p where p.id = new.profile_id;
  perform public.push_to(
    t,
    'طلب انضمام جديد',
    coalesce(who, 'طالب') || ' يطلب الانضمام إلى ' || coalesce(mname, 'المقياس'),
    'join_request',
    jsonb_build_object('module_id', new.module_id::text, 'request_id', new.id::text)
  );
  return new;
end $$;

drop trigger if exists join_request_push on public.join_requests;
create trigger join_request_push after insert on public.join_requests
  for each row execute function public.on_join_request();

-- 2. The teacher approves it: the student hears about it.
create or replace function public.on_join_decided() returns trigger
language plpgsql security definer set search_path = public as $$
declare mname text;
begin
  if new.status = 'approved' and coalesce(old.status, '') <> 'approved' then
    select m.name into mname from public.modules m where m.id = new.module_id;
    perform public.push_to(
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

drop trigger if exists join_decided_push on public.join_requests;
create trigger join_decided_push after update on public.join_requests
  for each row execute function public.on_join_decided();

-- 3. A mark moves: the student hears about it.
create or replace function public.on_grade_changed() returns trigger
language plpgsql security definer set search_path = public as $$
declare pid uuid;
begin
  if new.research = old.research and new.exam1 = old.exam1 and new.exam2 = old.exam2
     and new.participation = old.participation and new.attendance = old.attendance then
    return new;
  end if;
  select s.profile_id into pid from public.students s where s.id = new.student_id;
  perform public.push_to(
    pid,
    'تحديث في العلامات',
    'دخلت علامة جديدة في سجلّك.',
    'mark',
    jsonb_build_object('student_id', new.student_id::text)
  );
  return new;
end $$;

drop trigger if exists grade_push on public.grades;
create trigger grade_push after update on public.grades
  for each row execute function public.on_grade_changed();

-- 4. An absence is recorded: the student hears about it.
create or replace function public.on_absence() returns trigger
language plpgsql security definer set search_path = public as $$
declare pid uuid;
begin
  if new.state <> 'absent' then return new; end if;
  if tg_op = 'UPDATE' and old.state = 'absent' then return new; end if;
  select s.profile_id into pid from public.students s where s.id = new.student_id;
  perform public.push_to(
    pid,
    'غياب مسجّل',
    'سُجّل غياب عليك في حصة اليوم.',
    'absence',
    jsonb_build_object('session_id', new.session_id::text)
  );
  return new;
end $$;

drop trigger if exists absence_push on public.attendance;
create trigger absence_push after insert or update on public.attendance
  for each row execute function public.on_absence();

-- 5. The manager approves a teacher account: the teacher hears about it.
create or replace function public.on_teacher_approved() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.approved and not coalesce(old.approved, false) then
    perform public.push_to(
      new.id,
      'تم قبول حسابك',
      'حسابك في رفيق صار مفعّلاً. تقدر تدخل وتخدم.',
      'teacher_approved',
      '{}'::jsonb
    );
  end if;
  return new;
end $$;

drop trigger if exists teacher_approved_push on public.profiles;
create trigger teacher_approved_push after update on public.profiles
  for each row execute function public.on_teacher_approved();

-- One button that proves the whole path: it sends a notification to the
-- manager's own account. The sender answers a second later, in net._http_response,
-- so a wrong word or a wrong credential is visible without opening a log:
--   select public.push_selftest();
--   select status_code, content from net._http_response order by id desc limit 1;
-- The answer is one of: {"sent":1,...} a notification went out;
-- {"sent":0,"error":"no device tokens for that account"} nobody is signed in on
-- a phone yet; {"error":"..."} the sender names its own problem.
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

-- What is in place now.
select 'push_config' as part, (select count(*) from public.push_config) as rows
union all
select 'push_to', (select count(*) from pg_proc where proname = 'push_to')
union all
select 'triggers', (select count(*) from pg_trigger where tgname in
  ('join_request_push','join_decided_push','grade_push','absence_push','teacher_approved_push'));
