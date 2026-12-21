-- Role hardening, second pass.
--
-- attendance_owner and verifications_owner only checked that the row belonged
-- to the caller's own sessions/roster, never that the caller is a teacher.
-- Both now require the role as well.
--
-- devices_owner stays ownership-only on purpose: every account, students
-- included, registers its own phone for notifications. What it already
-- forbids is registering a row under someone else's id.
--
-- The student's card lived with no policy at all: a student could neither
-- read nor submit their own row (42501), so the card screen could only ever
-- say "not sent". The three policies below give the student their own row and
-- nothing else: read it, submit it, and re-submit it while it is still pending.

drop policy if exists attendance_owner on public.attendance;
create policy attendance_owner on public.attendance for all to authenticated
  using (
    public.is_teacher()
    and exists (
      select 1 from public.sessions s
      where s.id = attendance.session_id and s.teacher_id = auth.uid()
    )
  )
  with check (
    public.is_teacher()
    and exists (
      select 1 from public.sessions s
      where s.id = attendance.session_id and s.teacher_id = auth.uid()
    )
  );

drop policy if exists verifications_owner on public.verifications;
create policy verifications_owner on public.verifications for all to authenticated
  using (
    public.is_teacher()
    and exists (
      select 1 from public.students st
      where st.id = verifications.student_id and st.teacher_id = auth.uid()
    )
  )
  with check (
    public.is_teacher()
    and exists (
      select 1 from public.students st
      where st.id = verifications.student_id and st.teacher_id = auth.uid()
    )
  );

drop policy if exists verifications_student_read on public.verifications;
create policy verifications_student_read on public.verifications for select to authenticated
  using (profile_id = auth.uid());

drop policy if exists verifications_student_send on public.verifications;
create policy verifications_student_send on public.verifications for insert to authenticated
  with check (
    profile_id = auth.uid()
    and status = 'pending'
    and student_id is null
    and reviewed_by is null
    and reviewed_at is null
  );

drop policy if exists verifications_student_resend on public.verifications;
create policy verifications_student_resend on public.verifications for update to authenticated
  using (profile_id = auth.uid() and status = 'pending')
  with check (
    profile_id = auth.uid()
    and status = 'pending'
    and student_id is null
    and reviewed_by is null
    and reviewed_at is null
  );
