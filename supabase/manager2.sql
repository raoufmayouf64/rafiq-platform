-- Rafiq: the manager's two decisions, recreated, and a report of who is who.
-- Safe to run twice. Nothing here deletes data.

create or replace function public.decide_teacher(p_uid uuid, p_approve boolean)
returns boolean
language plpgsql security definer set search_path = public as $$
begin
  if not public.is_admin() then
    return false;
  end if;
  if p_approve then
    update public.profiles
       set approved = true, approved_by = auth.uid(), approved_at = now()
     where id = p_uid;
  else
    delete from public.profiles where id = p_uid;
  end if;
  return true;
end $$;

create or replace function public.review_card(p_uid uuid, p_approve boolean, p_reason text)
returns boolean
language plpgsql security definer set search_path = public as $$
declare
  reviewer text;
begin
  reviewer := public.my_role();
  if reviewer <> 'admin' and reviewer <> 'teacher' then
    return false;
  end if;
  update public.verifications
     set status = case when p_approve then 'approved' else 'rejected' end,
         reason = case when p_approve then '' else left(coalesce(p_reason, ''), 140) end,
         reviewed_by = auth.uid(),
         reviewed_at = now(),
         img = ''
   where profile_id = p_uid;
  if p_approve then
    update public.profiles
       set verified = true, verified_by = auth.uid(), verified_at = now()
     where id = p_uid;
  end if;
  return true;
end $$;

grant execute on function public.decide_teacher(uuid, boolean) to authenticated;
grant execute on function public.review_card(uuid, boolean, text) to authenticated;

-- What exists now, and who is who.
select 'decide_teacher' as fn,
       to_regprocedure('public.decide_teacher(uuid,boolean)') is not null as exists
union all
select 'review_card',
       to_regprocedure('public.review_card(uuid,boolean,text)') is not null;

select p.email,
       p.role,
       p.approved,
       p.verified,
       (u.email_confirmed_at is not null) as mail_confirmed
  from public.profiles p
  left join auth.users u on u.id = p.id
 order by case p.role when 'admin' then 0 when 'teacher' then 1 else 2 end, p.email;
