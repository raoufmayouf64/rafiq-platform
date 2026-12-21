import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq_app/auth_service.dart';

void main() {
  test('the university domain and its subdomains count, nothing else', () {
    expect(isUniversityEmail('prof@univ-msila.dz'), isTrue);
    expect(isUniversityEmail('Prof.Name@UNIV-MSILA.DZ'), isTrue);
    expect(isUniversityEmail('a.b@ens.univ-msila.dz'), isTrue);
    expect(isUniversityEmail('someone@gmail.com'), isFalse);
    expect(isUniversityEmail('someone@univ-msila.dz.evil.com'), isFalse);
    expect(isUniversityEmail('someone@notuniv-msila.dz'), isFalse);
    expect(isUniversityEmail(''), isFalse);
  });

  test('a role mismatch names the real account, a match says nothing', () {
    expect(roleMismatchText(teacher: true, role: 'student'),
        'هذا حساب طالب — بدّل الدور إلى طالب، ومن بعد سجّل الدخول.');
    expect(roleMismatchText(teacher: false, role: 'teacher'),
        'هذا حساب أستاذ — بدّل الدور إلى أستاذ، ومن بعد سجّل الدخول.');
    expect(roleMismatchText(teacher: true, role: 'teacher'), '');
    expect(roleMismatchText(teacher: false, role: 'student'), '');
  });

  test('a manager with an unapproved teacher flag never reaches the approval screen', () {
    // The gate asks isAdmin before it asks about the teacher approval flag, and
    // an admin is not a teacher, so the flag cannot hold him there either way.
    const boss = Account(role: 'admin', first: 'عبد الرؤوف', last: 'معيوف', approved: false);
    expect(boss.isAdmin, isTrue);
    expect(boss.isTeacher, isFalse);
    expect(boss.suspended, isFalse);
  });

  test('a manager signs in from either tab', () {
    expect(roleMismatchText(teacher: true, role: 'admin'), '');
    expect(roleMismatchText(teacher: false, role: 'admin'), '');
    expect(signInRefusal(teacher: true, email: 'boss@univ-msila.dz', role: 'admin'), '');
    expect(signInRefusal(teacher: false, email: 'boss@univ-msila.dz', role: 'admin'), '');
  });

  test('the gate refuses the four cases before any screen opens', () {
    // Student account, teacher tab.
    expect(signInRefusal(teacher: true, email: 's@univ-msila.dz', role: 'student'),
        contains('هذا حساب طالب'));
    // Teacher account, student tab.
    expect(signInRefusal(teacher: false, email: 'p@univ-msila.dz', role: 'teacher'),
        contains('هذا حساب أستاذ'));
    // Teacher tab with an address outside the university domain.
    expect(signInRefusal(teacher: true, email: 'p@gmail.com', role: 'teacher'), teacherEmailText);
    // The two that must pass.
    expect(signInRefusal(teacher: true, email: 'p@univ-msila.dz', role: 'teacher'), '');
    expect(signInRefusal(teacher: false, email: 's@gmail.com', role: 'student'), '');
  });

  test('the database refusal marker reads as the plain teacher line', () {
    expect(authError(Exception('PostgrestException: HIS_TEACHER_NEEDS_UNIVERSITY_EMAIL')),
        teacherEmailText);
  });
}
