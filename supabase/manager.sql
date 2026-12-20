-- Rafiq: what a manager does to other people's rows. Safe to run twice.
--
-- Reading the queue already works (a manager may read every profile). Writing
-- did not: the only update policy is "your own row", and the columns that carry
-- approval and verification are deliberately not writable by an ordinary user.
-- So the two decisions a manager makes are done here, as definer functions that
-- check who is asking.

-- 1. The card queue: a manager, or a teacher, may read the cards waiting.
drop policy if exists verifications_review on public.verifications;
create policy verifications_review on public.verifications for select to authenticated
  using (
    public.is_admin()
    or exists (select 1 from public.profiles p where p.id = auth.uid() and p.role = 'teacher')
  );

-- 2. Approve or reject a teacher's sign-up.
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
    -- The account keeps its mailbox but loses its profile, so it can no longer
    -- reach any role: the same effect the old rules had by deleting the row.
    delete from public.profiles where id = p_uid;
  end if;
  return true;
end $$;

-- 3. Accept or reject a student card.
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

-- 4. The release record the phone reads, now that a manager exists.
update public.app_release
   set build = 70,
       version = '1.6.9',
       url = 'https://github.com/raoufmayouf64/rafiq-platform/releases/download/v1.6.9-70/rafiq-platform.apk',
       md5 = '281a8d8c293e11b5fa3cad90679f33a3',
       size = 86395420
 where id = 1;
