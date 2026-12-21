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

  test('the database refusal marker reads as the plain teacher line', () {
    expect(authError(Exception('PostgrestException: HIS_TEACHER_NEEDS_UNIVERSITY_EMAIL')),
        teacherEmailText);
  });
}
