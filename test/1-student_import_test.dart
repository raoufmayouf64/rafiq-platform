import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq_app/excel_io.dart';
import 'package:rafiq_app/models.dart';
import 'package:rafiq_app/screens/students.dart';

/// Builds a one-sheet .xlsx from rows of text, the way a teacher's file arrives.
Uint8List _xlsx(List<List<String>> rows) {
  final book = Excel.createExcel();
  final sheet = book[book.getDefaultSheet()!];
  for (final r in rows) {
    sheet.appendRow([for (final c in r) TextCellValue(c)]);
  }
  return Uint8List.fromList(book.encode() ?? const []);
}

void main() {
  test('a plain table is read by its header names, not by column position', () {
    final bytes = _xlsx([
      ['الفوج', 'رقم التسجيل', 'اللقب', 'الاسم'],
      ['فوج 1', '262535652801', 'بعوني', 'ربيعة'],
      ['2', '262535652802', 'سعد', 'علي'],
      ['فوج 1', '262535652803', 'بلقاسم', 'نور'],
    ]);
    final parsed = parseStudents(bytes);
    expect(parsed.students.length, 3);
    expect(parsed.students[0].regNo, '262535652801');
    expect(parsed.students[0].lastName, 'بعوني');
    expect(parsed.students[0].group, 'فوج 1');
    final buckets = groupBuckets(parsed.students);
    expect(buckets.length, 2);
    expect(buckets.map((b) => b.count).reduce((a, b) => a + b), 3);
  });

  test('an attendance sheet keeps one group for the whole sheet', () {
    final rows = <List<String>>[
      ['جامعة محمد بوضياف - المسيلة'],
      [],
      ['كلية العلوم الانسانية والاجتماعية', '', '', '', '', '', '', '', '', 'الأستاذ (ة)'],
      ['نيابة العمادة', '', '', '', '', '', '', '', '', 'المقياس'],
      ['السنة الاولى جذع مشترك علوم انسانية'],
      [],
      ['', 'كشف حضور الطلبة للموسم الجامعي 2027/2026'],
      ['المجموعة : الثانية ======== الفوج : السابع'],
      ['الرقم', 'اللقب', 'الاسم', 'رقم التسجيل', 'شهر:', '', '', '', '', '', '', '', '', '', '', '', 'الملاحظة'],
      ['', '', '', '', 'يوم:', 'يوم:', 'يوم:', 'يوم:', 'يوم:', 'يوم:', 'يوم:', 'يوم:', 'يوم:', 'يوم:', 'يوم:', 'يوم:'],
    ];
    for (var i = 0; i < 37; i++) {
      rows.add([
        '${i + 1}'.padLeft(2, '0'),
        'لقب$i',
        'اسم$i',
        '26253565${(2800 + i)}',
      ]);
    }
    final parsed = parseStudents(_xlsx(rows));
    expect(parsed.students.length, 37, reason: 'every student row is a student');
    expect(parsed.sheetGroup, 'فوج 7 · مجموعة 2');
    expect(parsed.students.every((s) => s.group == 'فوج 7 · مجموعة 2'), isTrue);
    expect(parsed.students.first.regNo, '262535652800');
    final buckets = groupBuckets(parsed.students);
    expect(buckets.length, 1, reason: 'one group, one card');
    expect(buckets.first.count, 37);
    expect(Student.yearKey(buckets.first.label), '7');
  });

  test('a sheet with no group at all imports nothing and says why', () {
    final parsed = parseStudents(_xlsx([
      ['رقم التسجيل', 'اللقب', 'الاسم'],
      ['262535652801', 'بعوني', 'ربيعة'],
    ]));
    expect(parsed.students, isEmpty);
    expect(parsed.skippedNoGroup, 1);
  });
}
