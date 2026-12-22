-- The published build only ever moves forward.
--
-- Two builds can finish out of order: 96 published a minute after 97 and
-- GitHub called 96 "latest", so a phone on 96 was told it was up to date while
-- 97 existed. The release workflow now refuses to publish a build that is not
-- newer than the highest one already out, and this trigger is the same rule on
-- the database side, where the app reads its fallback: a lower build cannot
-- replace a higher one, whatever writes it.

create or replace function public.app_release_only_forward()
returns trigger language plpgsql as $$
begin
  if new.build < old.build then
    raise exception 'APP_RELEASE_BACKWARDS: build % cannot replace the published build %',
      new.build, old.build;
  end if;
  return new;
end $$;

drop trigger if exists app_release_only_forward on public.app_release;
create trigger app_release_only_forward
  before update on public.app_release
  for each row execute function public.app_release_only_forward();
