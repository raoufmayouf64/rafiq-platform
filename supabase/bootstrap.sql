-- Rafiq: the last paste. Run once, safe to run again.
--
-- 1. Clears everything the verification left behind, so the project holds only
--    real accounts from here on. The trial app's devices table and push
--    function are not touched.
-- 2. Makes the first account on an empty project the manager, approved, once.
-- 3. Repairs one policy that could not evaluate itself.

-- ---------------------------------------------------------------- 1. cleanup

-- Every test account made while checking the migration. Deleting the auth user
-- takes his profile, his module, his roster and his cards with it.
delete from auth.users where email like '%@rafiq-test.invalid';

-- The account created for the import that was cancelled before he decided to
-- sign up himself. He signs up with his own password.
delete from auth.users where email = 'abderrazzek.ghezal@univ-msila.dz';

-- Anything a deleted account left without an owner.
delete from public.modules m where not exists (select 1 from public.profiles p where p.id = m.teacher_id);
delete from public.students s where not exists (select 1 from public.profiles p where p.id = s.teacher_id);
delete from public.verifications v where v.profile_id is not null
  and not exists (select 1 from public.profiles p where p.id = v.profile_id);

-- ---------------------------------------------------------------- 2. bootstrap

-- The first profile on an empty project is the person who set it up: he is the
-- manager, and he is approved, because there is nobody above him to approve
-- him. The moment a second profile exists this branch never runs again.
create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  first_one boolean;
begin
  if to_regclass('public.teachers') is not null then
    begin
      insert into public.teachers (id, email, full_name)
      values (new.id, coalesce(new.email, ''), coalesce(new.raw_user_meta_data->>'full_name', ''))
      on conflict (id) do nothing;
    exception when others then null;
    end;
  end if;

  select count(*) = 0 into first_one from public.profiles;

  insert into public.profiles (id, email, role, first_name, last_name, approved)
  values (
    new.id,
    coalesce(new.email, ''),
    case when first_one then 'admin' else coalesce(new.raw_user_meta_data->>'role', 'student') end,
    coalesce(new.raw_user_meta_data->>'first', ''),
    coalesce(new.raw_user_meta_data->>'last', ''),
    first_one
  )
  on conflict (id) do nothing;
  return new;
end $$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.handle_new_user();

-- ---------------------------------------------------------------- 3. the policy

-- The old check read the profile row from inside the policy on the profile row,
-- so Postgres refused to evaluate it at all (42P17). The role is read through
-- the definer helper instead, which is the same test without the loop.
drop policy if exists profiles_update_self on public.profiles;
create policy profiles_update_self on public.profiles
  for update using (id = auth.uid())
  with check (id = auth.uid() and role = public.my_role());
