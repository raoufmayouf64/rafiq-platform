import 'dart:io';
import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'calc.dart';
import 'models.dart';

String _cell(Data? d) => d?.value?.toString().trim() ?? '';

/// Parses students from an .xlsx. Expected columns:
/// registration number, last name, first name, group, specialty, year.
/// A header row is skipped.
List<Student> parseStudents(Uint8List bytes) {
  final book = Excel.decodeBytes(bytes);
  if (book.tables.isEmpty) return [];
  final sheet = book.tables.values.first;
  final out = <Student>[];
  for (var r = 0; r < sheet.rows.length; r++) {
    final row = sheet.rows[r];
    final reg = row.isNotEmpty ? _cell(row[0]) : '';
    if (reg.isEmpty) continue;
    final looksLikeHeader = r == 0 && RegExp(r'[^\d/\-\s.]').hasMatch(reg) && reg.length > 3;
    if (looksLikeHeader) continue;
    out.add(Student(
      id: '',
      regNo: reg.endsWith('.0') ? reg.substring(0, reg.length - 2) : reg,
      lastName: row.length > 1 ? _cell(row[1]) : '',
      firstName: row.length > 2 ? _cell(row[2]) : '',
      group: row.length > 3 ? _cell(row[3]) : '',
      specialty: row.length > 4 ? _cell(row[4]) : '',
      year: row.length > 5 ? _cell(row[5]) : '',
    ));
  }
  return out;
}

Uint8List _encode(Excel book) {
  final bytes = book.encode();
  return Uint8List.fromList(bytes ?? const []);
}

Uint8List studentsXlsx(Snapshot s) {
  final book = Excel.createExcel();
  final sheet = book[book.getDefaultSheet()!];
  sheet.appendRow([
    TextCellValue('رقم التسجيل'),
    TextCellValue('اللقب'),
    TextCellValue('الاسم'),
    TextCellValue('الفوج'),
    TextCellValue('التخصص'),
    TextCellValue('السنة'),
  ]);
  for (final st in s.students) {
    sheet.appendRow([
      TextCellValue(st.regNo),
      TextCellValue(st.lastName),
      TextCellValue(st.firstName),
      TextCellValue(st.group),
      TextCellValue(st.specialty),
      TextCellValue(st.year),
    ]);
  }
  return _encode(book);
}

Uint8List attendanceXlsx(Snapshot s) {
  final book = Excel.createExcel();
  final sheet = book[book.getDefaultSheet()!];
  sheet.appendRow([
    TextCellValue('رقم التسجيل'),
    TextCellValue('الاسم الكامل'),
    for (final x in s.sessions) TextCellValue('حصة ${x.number}'),
    TextCellValue('نقاط الحضور /2'),
  ]);
  for (final st in s.students) {
    sheet.appendRow([
      TextCellValue(st.regNo),
      TextCellValue(st.fullName),
      for (final x in s.sessions) TextCellValue(Calc.statusOf(s, st.id, x.id).label),
      DoubleCellValue(double.parse((Calc.attendancePoints(s, st.id) ?? 0).toStringAsFixed(2))),
    ]);
  }
  return _encode(book);
}

Uint8List gradesXlsx(Snapshot s) {
  final book = Excel.createExcel();
  final sheet = book[book.getDefaultSheet()!];
  sheet.appendRow([
    for (final h in [
      'رقم التسجيل', 'الاسم الكامل', 'البحوث /6', 'الامتحان 1 /5', 'الامتحان 2 /5',
      'المشاركة /2', 'الحضور /2', 'المعدل /20', 'الوضعية'
    ])
      TextCellValue(h)
  ]);
  CellValue num(double? v) =>
      v == null ? TextCellValue('') : DoubleCellValue(double.parse(v.toStringAsFixed(2)));
  for (final st in s.students) {
    final g = s.grades[st.id] ?? const ManualGrades();
    final avg = Calc.average(s, st.id);
    sheet.appendRow([
      TextCellValue(st.regNo),
      TextCellValue(st.fullName),
      num(g.research),
      num(g.exam1),
      num(g.exam2),
      num(g.participation),
      num(Calc.attendancePoints(s, st.id)),
      num(avg),
      TextCellValue(Calc.statusLabel(avg)),
    ]);
  }
  return _encode(book);
}

/// Saves bytes to a temp file and opens the system share sheet.
Future<void> shareBytes(Uint8List bytes, String filename) async {
  final dir = await getTemporaryDirectory();
  final f = File('${dir.path}/$filename');
  await f.writeAsBytes(bytes, flush: true);
  await SharePlus.instance.share(ShareParams(files: [XFile(f.path)]));
}
