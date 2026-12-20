import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq_app/failure_text.dart';

/// A screen must not blame the connection for a refusal, and must not blame
/// the database for a dead network. These are the four answers it can give.
void main() {
  test('a dead network is named as a network', () {
    final t = failureText(const SocketException('Failed host lookup'),
        what: 'تعذر تحميل الامتحانات');
    expect(t, contains('تعذر الاتصال'));
    expect(t, isNot(contains('صلاحية')));
  });

  test('a refused row is named as a permission, not a connection', () {
    final t = failureText(
        Exception('PostgrestException(message: permission denied for table exams, code: 42501)'),
        what: 'لم يُحفظ الامتحان');
    expect(t, contains('صلاحية'));
    expect(t, isNot(contains('الشبكة')));
  });

  test('a missing table says the part is not switched on yet', () {
    final t = failureText(
        Exception('PostgrestException(message: relation "public.exams" does not exist, code: 42P01)'),
        what: 'تعذر تحميل الامتحانات');
    expect(t, contains('غير مفعّل'));
  });

  test('an unknown failure claims nothing it cannot tell', () {
    final t = failureText(Exception('weird'), what: 'لم يتم الحفظ');
    expect(t, contains('لم يتم الحفظ'));
    expect(t, isNot(contains('الشبكة')));
    expect(t, isNot(contains('صلاحية')));
  });
}
