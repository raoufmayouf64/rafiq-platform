-- Rafiq: the manager is the owner of one mailbox, not whoever signs up first.
-- Safe to run twice, and safe to run before or after his sign-up.

-- 1. The probe account made while checking the bootstrap. It spent the
--    "first profile" rule, which is exactly why that rule is replaced below.
delete from auth.users where email like 'probe-%@rafiq-test.invalid';
delete from public.profiles p where not exists (select 1 from auth.users u where u.id = p.id);

-- 2. The rule: the account on this mailbox is the manager and is approved.
--    Every other sign-up is an ordinary student or teacher, exactly as before.
create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  owner_mail constant text := 'abderrazzek.ghezal@univ-msila.dz';
  is_owner boolean;
begin
  if to_regclass('public.teachers') is not null then
    begin
      insert into public.teachers (id, email, full_name)
      values (new.id, coalesce(new.email, ''), coalesce(new.raw_user_meta_data->>'full_name', ''))
      on conflict (id) do nothing;
    exception when others then null;
    end;
  end if;

  is_owner := lower(coalesce(new.email, '')) = owner_mail;

  insert into public.profiles (id, email, role, first_name, last_name, approved)
  values (
    new.id,
    coalesce(new.email, ''),
    case when is_owner then 'admin' else coalesce(new.raw_user_meta_data->>'role', 'student') end,
    coalesce(new.raw_user_meta_data->>'first', ''),
    coalesce(new.raw_user_meta_data->>'last', ''),
    is_owner
  )
  on conflict (id) do nothing;
  return new;
end $$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.handle_new_user();

-- 3. If he has already signed up, this puts him where the trigger would have.
update public.profiles
   set role = 'admin', approved = true
 where lower(email) = 'abderrazzek.ghezal@univ-msila.dz';
