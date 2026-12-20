-- Rafiq on PostgreSQL (Supabase).
-- Replaces the Firestore document model with tables and RLS policies.
-- One row per thing; no document nesting. The app's screens are unchanged.

create extension if not exists pgcrypto;

-- ---------------------------------------------------------------- people

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  role text not null default 'student' check (role in ('teacher','student','admin')),
  first_name text not null default '',
  last_name text not null default '',
  email text not null default '',
  -- student fields, empty on a teacher
  bac text not null default '',
  specialty text not null default '',
  year text not null default '',
  group_name text not null default '',
  gk text not null default '',
  faculty_id text not null default '',
  department_id text not null default '',
  specialty_id text not null default '',
  approved boolean not null default true,
  created_at timestamptz not null default now()
);

create index if not exists profiles_role_idx on public.profiles(role);
create index if not exists profiles_bac_idx on public.profiles(bac);

-- The duplicate registry: only hashes, readable before sign-in.
create table if not exists public.registry (
  kind text not null check (kind in ('r','n')),
  key_hash text not null,
  uid uuid,
  created_at timestamptz not null default now(),
  primary key (kind, key_hash)
);

-- ---------------------------------------------------------------- the tree

create table if not exists public.faculties (
  id text primary key,
  name text not null,
  type text not null default 'كلية',
  ord int not null default 0,
  active boolean not null default true
);

create table if not exists public.departments (
  id text primary key,
  faculty_id text not null references public.faculties(id) on delete cascade,
  name text not null,
  ord int not null default 0,
  active boolean not null default true
);

-- A common core hangs directly off the faculty, beside the departments.
create table if not exists public.branches (
  id text primary key,
  faculty_id text not null references public.faculties(id) on delete cascade,
  name text not null,
  cycle text not null default 'ليسانس',
  year text not null default '',
  ord int not null default 0,
  active boolean not null default true,
  groups text[] not null default '{}'
);

create table if not exists public.specialties (
  id text primary key,
  department_id text not null references public.departments(id) on delete cascade,
  name text not null,
  cycle text not null default 'ليسانس',
  year text not null default '',
  parent_id text not null default '',
  ord int not null default 0,
  active boolean not null default true,
  aliases text[] not null default '{}',
  groups text[] not null default '{}'
);

create index if not exists departments_faculty_idx on public.departments(faculty_id);
create index if not exists branches_faculty_idx on public.branches(faculty_id);
create index if not exists specialties_department_idx on public.specialties(department_id);

-- ---------------------------------------------------------------- modules

create table if not exists public.modules (
  id uuid primary key default gen_random_uuid(),
  teacher_id uuid not null references public.profiles(id) on delete cascade,
  portal_code text unique,
  name text not null default 'اسم المقياس',
  level text not null default '',
  specialty text not null default '',
  semester text not null default '',
  unit text not null default '',
  hours text not null default '',
  coef text not null default '',
  credit text not null default '',
  objectives text[] not null default '{}',
  axes text[] not null default '{}',
  rubric jsonb not null default '[]'::jsonb,
  prof_name text not null default '',
  prof_bio text not null default '',
  prof_title text not null default '',
  faculty_id text not null default '',
  department_id text not null default '',
  specialty_id text not null default '',
  published boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists modules_teacher_idx on public.modules(teacher_id);
create index if not exists modules_specialty_idx on public.modules(specialty_id);

create table if not exists public.module_groups (
  module_id uuid not null references public.modules(id) on delete cascade,
  group_name text not null,
  primary key (module_id, group_name)
);

create table if not exists public.announcements (
  id uuid primary key default gen_random_uuid(),
  module_id uuid not null references public.modules(id) on delete cascade,
  title text not null default '',
  body text not null default '',
  at timestamptz not null default now()
);

-- ---------------------------------------------------------------- roster

-- The trial app left a demo `students` and `marks` here. `create table if not
-- exists` would silently keep the trial's columns under this name, so the two
-- demo tables are dropped first. The trial's `teachers`, `devices` and its push
-- function are left alone: the notification demo keeps working.
drop table if exists public.marks cascade;
drop table if exists public.students cascade;

create table if not exists public.students (
  id uuid primary key default gen_random_uuid(),
  teacher_id uuid not null references public.profiles(id) on delete cascade,
  profile_id uuid references public.profiles(id) on delete set null,
  reg_no text not null,
  first_name text not null default '',
  last_name text not null default '',
  group_name text not null default '',
  specialty text not null default '',
  year text not null default '',
  email text not null default '',
  phone text not null default '',
  created_at timestamptz not null default now(),
  constraint students_reg_unique unique (teacher_id, reg_no)
);

create index if not exists students_teacher_idx on public.students(teacher_id);
create index if not exists students_profile_idx on public.students(profile_id);

create table if not exists public.join_requests (
  id uuid primary key default gen_random_uuid(),
  module_id uuid not null references public.modules(id) on delete cascade,
  profile_id uuid not null references public.profiles(id) on delete cascade,
  reg_no text not null default '',
  full_name text not null default '',
  group_chosen text not null default '',
  group_final text not null default '',
  status text not null default 'pending' check (status in ('pending','approved','rejected')),
  reason text not null default '',
  at timestamptz not null default now(),
  decided_at timestamptz,
  unique (module_id, profile_id)
);

create index if not exists join_requests_module_idx on public.join_requests(module_id, status);

-- ---------------------------------------------------------------- teaching

create table if not exists public.sessions (
  id uuid primary key default gen_random_uuid(),
  teacher_id uuid not null references public.profiles(id) on delete cascade,
  module_id uuid references public.modules(id) on delete cascade,
  number int not null default 1,
  held_on date not null default current_date,
  groups text[] not null default '{}'
);

create table if not exists public.attendance (
  session_id uuid not null references public.sessions(id) on delete cascade,
  student_id uuid not null references public.students(id) on delete cascade,
  state text not null default 'absent',
  primary key (session_id, student_id)
);

create table if not exists public.grades (
  student_id uuid primary key references public.students(id) on delete cascade,
  teacher_id uuid not null references public.profiles(id) on delete cascade,
  research numeric(5,2) not null default 0,
  exam1 numeric(5,2) not null default 0,
  exam2 numeric(5,2) not null default 0,
  participation numeric(5,2) not null default 0,
  attendance numeric(5,2) not null default 0,
  updated_at timestamptz not null default now()
);

create table if not exists public.assignments (
  id uuid primary key default gen_random_uuid(),
  module_id uuid not null references public.modules(id) on delete cascade,
  title text not null default '',
  body text not null default '',
  due_at timestamptz,
  at timestamptz not null default now()
);

create table if not exists public.submissions (
  id uuid primary key default gen_random_uuid(),
  assignment_id uuid references public.assignments(id) on delete cascade,
  module_id uuid not null references public.modules(id) on delete cascade,
  student_id uuid not null references public.students(id) on delete cascade,
  body text not null default '',
  file_path text not null default '',
  at timestamptz not null default now(),
  unique (assignment_id, student_id)
);

-- ---------------------------------------------------------------- talk

create table if not exists public.threads (
  id uuid primary key default gen_random_uuid(),
  module_id uuid not null references public.modules(id) on delete cascade,
  title text not null default '',
  at timestamptz not null default now()
);

create table if not exists public.messages (
  id uuid primary key default gen_random_uuid(),
  thread_id uuid not null references public.threads(id) on delete cascade,
  author_id uuid references public.profiles(id) on delete set null,
  body text not null default '',
  at timestamptz not null default now()
);

create table if not exists public.reports (
  id uuid primary key default gen_random_uuid(),
  author_id uuid references public.profiles(id) on delete set null,
  body text not null default '',
  device text not null default '',
  at timestamptz not null default now()
);

create table if not exists public.notices (
  id uuid primary key default gen_random_uuid(),
  body text not null default '',
  at timestamptz not null default now()
);

create table if not exists public.group_locks (
  module_id uuid not null references public.modules(id) on delete cascade,
  group_name text not null,
  teacher_id uuid not null references public.profiles(id) on delete cascade,
  primary key (module_id, group_name)
);

create table if not exists public.verifications (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references public.students(id) on delete cascade,
  photo_path text not null default '',
  status text not null default 'pending' check (status in ('pending','approved','rejected')),
  at timestamptz not null default now()
);

-- The release the phone reads. One row.
create table if not exists public.app_release (
  id int primary key default 1 check (id = 1),
  build int not null default 0,
  version text not null default '',
  url text not null default '',
  md5 text not null default '',
  size bigint not null default 0,
  notes text not null default ''
);

-- ---------------------------------------------------------------- helpers

-- The signed-in person's role, read once per statement instead of per row.
create or replace function public.my_role() returns text
language sql stable security definer set search_path = public as $$
  select coalesce((select role from public.profiles where id = auth.uid()), '')
$$;

create or replace function public.is_admin() returns boolean
language sql stable security definer set search_path = public as $$
  select public.my_role() = 'admin'
$$;

-- A new auth user gets his profile row, so the app never creates it.
create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  -- The trial app's own row, kept while that table is still around, so the
  -- notification demo it depends on keeps working during the migration.
  if to_regclass('public.teachers') is not null then
    begin
      insert into public.teachers (id, email, full_name)
      values (new.id, coalesce(new.email, ''), coalesce(new.raw_user_meta_data->>'full_name', ''))
      on conflict (id) do nothing;
    exception when others then null;
    end;
  end if;

  insert into public.profiles (id, email, role, first_name, last_name)
  values (
    new.id,
    coalesce(new.email, ''),
    coalesce(new.raw_user_meta_data->>'role', 'student'),
    coalesce(new.raw_user_meta_data->>'first', ''),
    coalesce(new.raw_user_meta_data->>'last', '')
  )
  on conflict (id) do nothing;
  return new;
end $$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.handle_new_user();

-- ---------------------------------------------------------------- RLS

alter table public.profiles        enable row level security;
alter table public.registry        enable row level security;
alter table public.faculties       enable row level security;
alter table public.departments     enable row level security;
alter table public.branches        enable row level security;
alter table public.specialties     enable row level security;
alter table public.modules         enable row level security;
alter table public.module_groups   enable row level security;
alter table public.announcements   enable row level security;
alter table public.students        enable row level security;
alter table public.join_requests   enable row level security;
alter table public.sessions        enable row level security;
alter table public.attendance      enable row level security;
alter table public.grades          enable row level security;
alter table public.assignments     enable row level security;
alter table public.submissions     enable row level security;
alter table public.threads         enable row level security;
alter table public.messages        enable row level security;
alter table public.reports         enable row level security;
alter table public.notices         enable row level security;
alter table public.group_locks     enable row level security;
alter table public.verifications   enable row level security;
alter table public.app_release     enable row level security;

-- profiles: himself, plus the students of his own modules, plus the admin.
drop policy if exists profiles_self on public.profiles;
create policy profiles_self on public.profiles
  for select using (
    id = auth.uid()
    or public.is_admin()
    or exists (select 1 from public.students s where s.profile_id = profiles.id and s.teacher_id = auth.uid())
  );

drop policy if exists profiles_update_self on public.profiles;
create policy profiles_update_self on public.profiles
  for update using (id = auth.uid()) with check (id = auth.uid() and role = (select p.role from public.profiles p where p.id = auth.uid()));

-- registry: hashes only; anon reads to refuse a duplicate, signed-in creates.
drop policy if exists registry_read on public.registry;
create policy registry_read on public.registry for select using (true);
drop policy if exists registry_insert on public.registry;
create policy registry_insert on public.registry for insert to authenticated with check (uid = auth.uid());
drop policy if exists registry_admin on public.registry;
create policy registry_admin on public.registry for all to authenticated using (public.is_admin()) with check (public.is_admin());

-- the tree: public read, admin writes. No account needed to sign up.
do $$
declare t text;
begin
  foreach t in array array['faculties','departments','branches','specialties'] loop
    execute format('drop policy if exists %I_read on public.%I', t, t);
    execute format('create policy %I_read on public.%I for select using (true)', t, t);
    execute format('drop policy if exists %I_admin on public.%I', t, t);
    execute format('create policy %I_admin on public.%I for all to authenticated using (public.is_admin()) with check (public.is_admin())', t, t);
  end loop;
end $$;

-- modules: his own; a student reads the modules he is in.
drop policy if exists modules_teacher on public.modules;
create policy modules_teacher on public.modules
  for all to authenticated using (teacher_id = auth.uid()) with check (teacher_id = auth.uid());
drop policy if exists modules_student_read on public.modules;
create policy modules_student_read on public.modules for select to authenticated using (
  exists (select 1 from public.join_requests r
          where r.module_id = modules.id and r.profile_id = auth.uid() and r.status = 'approved')
);
drop policy if exists modules_admin on public.modules;
create policy modules_admin on public.modules for all to authenticated using (public.is_admin()) with check (public.is_admin());

do $$
declare t text;
begin
  foreach t in array array['module_groups','announcements','assignments','threads'] loop
    execute format('drop policy if exists %I_owner on public.%I', t, t);
    execute format(
      'create policy %I_owner on public.%I for all to authenticated using (
         exists (select 1 from public.modules m where m.id = %I.module_id and m.teacher_id = auth.uid())
       ) with check (
         exists (select 1 from public.modules m where m.id = %I.module_id and m.teacher_id = auth.uid())
       )', t, t, t, t);
    execute format('drop policy if exists %I_student_read on public.%I', t, t);
    execute format(
      'create policy %I_student_read on public.%I for select to authenticated using (
         exists (select 1 from public.join_requests r
                 where r.module_id = %I.module_id and r.profile_id = auth.uid() and r.status = ''approved'')
       )', t, t, t);
  end loop;
end $$;

-- roster: the teacher owns his rows; a student sees his own row.
drop policy if exists students_owner on public.students;
create policy students_owner on public.students
  for all to authenticated using (teacher_id = auth.uid()) with check (teacher_id = auth.uid());
drop policy if exists students_self_read on public.students;
create policy students_self_read on public.students for select to authenticated using (profile_id = auth.uid());
drop policy if exists students_admin on public.students;
create policy students_admin on public.students for all to authenticated using (public.is_admin()) with check (public.is_admin());

-- join requests: the student asks, the teacher of that module answers.
drop policy if exists join_requests_student on public.join_requests;
create policy join_requests_student on public.join_requests
  for insert to authenticated with check (profile_id = auth.uid());
drop policy if exists join_requests_read on public.join_requests;
create policy join_requests_read on public.join_requests for select to authenticated using (
  profile_id = auth.uid()
  or exists (select 1 from public.modules m where m.id = join_requests.module_id and m.teacher_id = auth.uid())
);
drop policy if exists join_requests_teacher on public.join_requests;
create policy join_requests_teacher on public.join_requests for update to authenticated using (
  exists (select 1 from public.modules m where m.id = join_requests.module_id and m.teacher_id = auth.uid())
) with check (
  exists (select 1 from public.modules m where m.id = join_requests.module_id and m.teacher_id = auth.uid())
);

-- sessions, attendance, grades: teacher owns; the student reads his own.
do $$
declare t text;
declare own text;
begin
  foreach t in array array['sessions','grades','attendance'] loop
    execute format('drop policy if exists %I_owner on public.%I', t, t);
  end loop;
  execute 'create policy sessions_owner on public.sessions for all to authenticated
             using (teacher_id = auth.uid()) with check (teacher_id = auth.uid())';
  execute 'create policy grades_owner on public.grades for all to authenticated
             using (teacher_id = auth.uid()) with check (teacher_id = auth.uid())';
  execute 'create policy attendance_owner on public.attendance for all to authenticated using (
             exists (select 1 from public.sessions s where s.id = attendance.session_id and s.teacher_id = auth.uid())
           ) with check (
             exists (select 1 from public.sessions s where s.id = attendance.session_id and s.teacher_id = auth.uid())
           )';
  execute 'create policy attendance_student_read on public.attendance for select to authenticated using (
             exists (select 1 from public.students st where st.id = attendance.student_id and st.profile_id = auth.uid())
           )';
  execute 'create policy sessions_student_read on public.sessions for select to authenticated using (
             exists (select 1 from public.students st
                     join public.join_requests r on r.profile_id = st.profile_id and r.status = ''approved''
                     where st.profile_id = auth.uid() and r.module_id = sessions.module_id)
           )';
  execute 'create policy grades_student_read on public.grades for select to authenticated using (
             exists (select 1 from public.students st where st.id = grades.student_id and st.profile_id = auth.uid())
           )';
end $$;

-- submissions and messages: the author writes, the module's teacher reads.
drop policy if exists submissions_student on public.submissions;
create policy submissions_student on public.submissions for all to authenticated using (
  exists (select 1 from public.students st where st.id = submissions.student_id and st.profile_id = auth.uid())
) with check (
  exists (select 1 from public.students st where st.id = submissions.student_id and st.profile_id = auth.uid())
);
drop policy if exists submissions_teacher on public.submissions;
create policy submissions_teacher on public.submissions for select to authenticated using (
  exists (select 1 from public.modules m where m.id = submissions.module_id and m.teacher_id = auth.uid())
);

drop policy if exists messages_author on public.messages;
create policy messages_author on public.messages for insert to authenticated with check (author_id = auth.uid());
drop policy if exists messages_read on public.messages;
create policy messages_read on public.messages for select to authenticated using (
  exists (select 1 from public.threads t join public.modules m on m.id = t.module_id
          where t.id = messages.thread_id
            and (m.teacher_id = auth.uid()
                 or exists (select 1 from public.join_requests r
                            where r.module_id = m.id and r.profile_id = auth.uid() and r.status = 'approved')))
);

-- reports and notices: anyone signed in may write a report; the admin reads.
drop policy if exists reports_insert on public.reports;
create policy reports_insert on public.reports for insert to authenticated with check (author_id = auth.uid());
drop policy if exists reports_admin on public.reports;
create policy reports_admin on public.reports for select to authenticated using (public.is_admin());

drop policy if exists notices_read on public.notices;
create policy notices_read on public.notices for select using (true);
drop policy if exists notices_admin on public.notices;
create policy notices_admin on public.notices for all to authenticated using (public.is_admin()) with check (public.is_admin());

drop policy if exists group_locks_owner on public.group_locks;
create policy group_locks_owner on public.group_locks for all to authenticated using (
  exists (select 1 from public.modules m where m.id = group_locks.module_id and m.teacher_id = auth.uid())
) with check (
  exists (select 1 from public.modules m where m.id = group_locks.module_id and m.teacher_id = auth.uid())
);

drop policy if exists verifications_owner on public.verifications;
create policy verifications_owner on public.verifications for all to authenticated using (
  exists (select 1 from public.students st where st.id = verifications.student_id and st.teacher_id = auth.uid())
) with check (
  exists (select 1 from public.students st where st.id = verifications.student_id and st.teacher_id = auth.uid())
);

drop policy if exists app_release_read on public.app_release;
create policy app_release_read on public.app_release for select using (true);
drop policy if exists app_release_admin on public.app_release;
create policy app_release_admin on public.app_release for all to authenticated using (public.is_admin()) with check (public.is_admin());

-- ---------------------------------------------------------------- grants

grant usage on schema public to anon, authenticated;
grant select on public.faculties, public.departments, public.branches, public.specialties to anon, authenticated;
grant select on public.registry to anon;
grant select on public.app_release to anon, authenticated;
grant select, insert, update, delete on all tables in schema public to authenticated;
grant usage, select on all sequences in schema public to authenticated;

-- ---------------------------------------------------------------- storage

insert into storage.buckets (id, name, public)
values ('cards', 'cards', false)
on conflict (id) do nothing;

drop policy if exists cards_owner on storage.objects;
create policy cards_owner on storage.objects for all to authenticated
  using (bucket_id = 'cards' and (storage.foldername(name))[1] = auth.uid()::text)
  with check (bucket_id = 'cards' and (storage.foldername(name))[1] = auth.uid()::text);

drop policy if exists cards_teacher on storage.objects;
create policy cards_teacher on storage.objects for select to authenticated
  using (
    bucket_id = 'cards'
    and exists (select 1 from public.students st where st.id::text = (storage.foldername(name))[1] and st.teacher_id = auth.uid())
  );

-- the one row the phone reads
insert into public.app_release (id, build, version, url, md5, size, notes)
values (1, 0, '', '', '', 0, '')
on conflict (id) do nothing;


-- ---------------------------------------------------------------- verification

-- What the migration checker compares against: one row per table and column.
create or replace view public.schema_report as
select table_name, column_name, data_type
from information_schema.columns
where table_schema = 'public'
order by table_name, ordinal_position;

grant select on public.schema_report to anon, authenticated;
