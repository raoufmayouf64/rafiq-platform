-- Rafiq: the module list a teacher picks from, and the rule that one module
-- belongs to one teacher.
--
-- Two things, both additive and safe to run twice:
--   1. module_catalog(...) — the names the platform already carries, so the
--      add-module sheet offers a list instead of making him retype a name that
--      already exists. Each name says whether it is taken, and whether it is
--      already his own.
--
-- A module whose owner is not a live profile is ignored by both: a row left
-- behind by an account that no longer exists must never block a real teacher
-- from creating his own module with that name, and must never show as taken.
--   2. a trigger that refuses a second module with the same name, specialty and
--      level. The refusal is a sentence the app shows, never a silent
--      duplicate row and never a bare database error.
--
-- Neither function changes any existing row. Running this file again replaces
-- the function and the trigger and touches no data.

-- 1. The list to pick from ------------------------------------------------
create or replace function public.module_catalog(
  p_specialty text default '',
  p_level text default ''
)
returns table (name text, taken boolean, mine boolean)
language sql
security definer
set search_path = public
stable
as $$
  with rows as (
    select trim(m.name) as name,
           (m.teacher_id is distinct from auth.uid()) as other_owner,
           (m.teacher_id = auth.uid()) as own
      from public.modules m
     where trim(coalesce(m.name, '')) <> ''
       and upper(trim(m.name)) <> upper('اسم المقياس')
       -- live owner only: a ghost row blocks nothing
       and exists (select 1 from public.profiles p where p.id = m.teacher_id)
       and (trim(coalesce(p_specialty, '')) = ''
            or upper(trim(coalesce(m.specialty, ''))) = upper(trim(p_specialty)))
       and (trim(coalesce(p_level, '')) = ''
            or upper(trim(coalesce(m.level, ''))) = upper(trim(p_level)))
  )
  select min(r.name) as name,
         bool_or(r.other_owner) as taken,
         bool_or(r.own) as mine
    from rows r
   group by upper(trim(r.name))
   order by 1;
$$;

grant execute on function public.module_catalog(text, text) to authenticated;

-- 2. One module, one teacher ---------------------------------------------
-- Same name in the same specialty and level: refused. The message carries a
-- marker the app matches, so it can show its own sentence in Arabic.
create or replace function public.modules_unique_name()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if trim(coalesce(new.name, '')) = ''
     or upper(trim(new.name)) = upper('اسم المقياس') then
    return new;
  end if;
  if exists (
    select 1
      from public.modules m
     where m.id is distinct from new.id
       -- live owner only: a module nobody owns cannot stand in the way
       and exists (select 1 from public.profiles p where p.id = m.teacher_id)
       and upper(trim(coalesce(m.name, ''))) = upper(trim(new.name))
       and upper(trim(coalesce(m.specialty, ''))) = upper(trim(coalesce(new.specialty, '')))
       and upper(trim(coalesce(m.level, ''))) = upper(trim(coalesce(new.level, '')))
  ) then
    raise exception using
      message = 'HIS_MODULE_ALREADY_TAKEN',
      detail  = 'هذا المقياس مسجّل عند أستاذ آخر',
      hint    = 'اختر مقياساً آخر أو غيّر التخصص أو المستوى';
  end if;
  return new;
end;
$$;

drop trigger if exists modules_unique_name on public.modules;
create trigger modules_unique_name
  before insert or update of name, specialty, level on public.modules
  for each row execute function public.modules_unique_name();

-- 3. What the list looks like right now (read-only, for the record) --------
select name, taken, mine
  from public.module_catalog('', '')
 limit 40;
