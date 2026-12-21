-- Rafiq: the module chat is for the module's own people.
--
-- Until now the four chat policies admitted anyone signed in whose profile
-- carried a registration number: no request, no approval, no roster. Any
-- account that knew a module id could read and write that module's chat.
--
-- The condition added is the approved join request — public.is_module_student,
-- which reads join_requests, not the roster. So a student the teacher approved
-- keeps working even if the roster was never filled in, and a student who was
-- never approved is refused. The teacher keeps his own access unchanged.
--
-- Nothing else changes: submissions, the discussion (threads/messages) and the
-- roster already gate on the approved request and are not touched here.
-- Safe to run twice: drop + create.

drop policy if exists chat_threads_read on public.chat_threads;
create policy chat_threads_read on public.chat_threads for select to authenticated
  using (public.is_module_teacher(module_id)
         or (reg = public.my_reg() and public.is_module_student(module_id)));

drop policy if exists chat_threads_write on public.chat_threads;
create policy chat_threads_write on public.chat_threads for all to authenticated
  using (public.is_module_teacher(module_id)
         or (reg = public.my_reg() and public.is_module_student(module_id)))
  with check (public.is_module_teacher(module_id)
         or (reg = public.my_reg() and public.is_module_student(module_id)));

drop policy if exists chat_msgs_read on public.chat_msgs;
create policy chat_msgs_read on public.chat_msgs for select to authenticated
  using (public.is_module_teacher(module_id)
         or (reg = public.my_reg() and public.is_module_student(module_id)));

drop policy if exists chat_msgs_write on public.chat_msgs;
create policy chat_msgs_write on public.chat_msgs for insert to authenticated
  with check (public.is_module_teacher(module_id)
         or (reg = public.my_reg() and public.is_module_student(module_id)));

select policyname, cmd, qual, with_check
  from pg_policies
 where schemaname = 'public' and tablename in ('chat_threads','chat_msgs')
 order by tablename, policyname;
