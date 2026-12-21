-- Rafiq: approving a join request lands on the roster row that is already
-- there, instead of putting the same student in the list twice.
--
-- A teacher imports his list first and a student signs up after: the roster
-- already carries that registration number, so approval must attach the account
-- to that row. One row keeps one set of marks and one set of absences.
--
-- The match is on the registration number with everything but letters and
-- digits removed, so «2023/356», «2023 356» and «2023-356» are the same
-- student, and Arabic-Indic digits are folded to Latin ones first.
--
-- Safe to run twice: create or replace only.

-- The comparison key for a registration number.
create or replace function public.rafiq_reg_key(p text)
returns text
language sql
immutable
as $$
  select regexp_replace(
           translate(lower(trim(coalesce(p, ''))),
                     '٠١٢٣٤٥٦٧٨٩', '0123456789'),
           '[^a-z0-9]', '', 'g');
$$;

-- Approve one request. Returns what it did and which roster row carries it:
--   ('linked', student_id) the account was attached to the row already there
--   ('added',  student_id) no row carried that number, so one was created
create or replace function public.rafiq_approve_join(
  p_module uuid,
  p_profile uuid,
  p_group text default null
)
returns table (action text, student_id uuid)
language plpgsql
security definer
set search_path = public
as $$
declare
  r     public.join_requests;
  prof  public.profiles;
  mod   public.modules;
  key   text;
  sid   uuid;
  g     text;
  tid   uuid;
begin
  select * into mod from public.modules where id = p_module;
  if mod.id is null then
    raise exception 'no such module';
  end if;
  if not (public.is_module_teacher(p_module) or public.is_admin()) then
    raise exception 'not the teacher of this module';
  end if;

  select * into r from public.join_requests
   where module_id = p_module and profile_id = p_profile;
  if r.id is null then
    raise exception 'no join request for that account in this module';
  end if;

  select * into prof from public.profiles where id = p_profile;

  g := coalesce(nullif(trim(p_group), ''),
                nullif(trim(r.group_final), ''),
                nullif(trim(r.group_chosen), ''),
                '');

  update public.join_requests
     set status = 'approved',
         decided_at = now(),
         group_final = g
   where id = r.id;

  tid := mod.teacher_id;
  key := public.rafiq_reg_key(coalesce(nullif(r.reg_no, ''), prof.bac));
  if key = '' then
    key := public.rafiq_reg_key(r.full_name);
  end if;

  -- A roster row for this number that no account holds yet.
  select s.id into sid
    from public.students s
   where s.module_id = p_module
     and s.profile_id is null
     and public.rafiq_reg_key(s.reg_no) = key
   limit 1;

  if sid is not null then
    update public.students s
       set profile_id = p_profile,
           group_name = case when coalesce(s.group_name, '') = '' then g else s.group_name end,
           first_name = case when coalesce(s.first_name, '') = '' then coalesce(prof.first_name, '') else s.first_name end,
           last_name  = case when coalesce(s.last_name, '')  = '' then coalesce(prof.last_name, '')  else s.last_name  end,
           email      = case when coalesce(s.email, '')      = '' then coalesce(prof.email, '')      else s.email      end
     where s.id = sid;
    return query select 'linked'::text, sid;
    return;
  end if;

  -- The same number may already sit in another of this teacher's modules: the
  -- unique rule is per teacher, so attach that row rather than fail.
  select s.id into sid
    from public.students s
   where s.teacher_id = tid
     and public.rafiq_reg_key(s.reg_no) = key
   limit 1;

  if sid is not null then
    update public.students s
       set profile_id = coalesce(s.profile_id, p_profile),
           group_name = case when coalesce(s.group_name, '') = '' then g else s.group_name end,
           email      = case when coalesce(s.email, '') = '' then coalesce(prof.email, '') else s.email end
     where s.id = sid;
    return query select 'linked'::text, sid;
    return;
  end if;

  insert into public.students
    (teacher_id, profile_id, reg_no, first_name, last_name, group_name, specialty, year, email)
  values
    (tid, p_profile,
     coalesce(nullif(r.reg_no, ''), nullif(prof.bac, ''), ''),
     coalesce(nullif(prof.first_name, ''), r.full_name),
     coalesce(prof.last_name, ''),
     g,
     coalesce(prof.specialty, ''), coalesce(prof.year, ''), coalesce(prof.email, ''))
  returning id into sid;

  return query select 'added'::text, sid;
end $$;

revoke all on function public.rafiq_approve_join(uuid, uuid, text) from public, anon;
grant execute on function public.rafiq_approve_join(uuid, uuid, text) to authenticated;
grant execute on function public.rafiq_reg_key(text) to authenticated;
