-- A public sign-up chooses teacher or student, and nothing else.
--
-- handle_new_user used to carry the owner's address as a bootstrap: whoever
-- signed up with it became an admin, approved, with nobody deciding. Email
-- confirmation is off on this project, so that rule trusted a typed address
-- rather than a mailbox, and it would have fired again if that account were
-- ever deleted.
--
-- Now the trigger writes exactly one of two roles, whatever the client sends,
-- and every new account waits for a decision. The bootstrap is a single manual
-- step through the API on the first profile, which cannot repeat from outside.

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path to 'public'
as $function$
declare
  wanted text;
begin
  if to_regclass('public.teachers') is not null then
    begin
      insert into public.teachers (id, email, full_name)
      values (new.id, coalesce(new.email, ''), coalesce(new.raw_user_meta_data->>'full_name', ''))
      on conflict (id) do nothing;
    exception when others then null;
    end;
  end if;

  wanted := case
              when lower(coalesce(new.raw_user_meta_data->>'role', '')) = 'teacher' then 'teacher'
              else 'student'
            end;

  insert into public.profiles (id, email, role, first_name, last_name, approved)
  values (
    new.id,
    coalesce(new.email, ''),
    wanted,
    coalesce(new.raw_user_meta_data->>'first', ''),
    coalesce(new.raw_user_meta_data->>'last', ''),
    false
  )
  on conflict (id) do nothing;
  return new;
end $function$;
