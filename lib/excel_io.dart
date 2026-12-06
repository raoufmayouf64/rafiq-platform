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

/// One attendance cell parsed from a register file.
class RegisterCell {
  final String studentId;
  final String sessionId;
  final AttStatus status;
  final bool changed;
  const RegisterCell(this.studentId, this.sessionId, this.status, this.changed);
}

/// Result of parsing an attendance register .xlsx against the current data.
class RegisterParse {
  final List<RegisterCell> cells;
  final List<String> problems;
  final int matchedStudents;
  final int matchedSessions;
  final int filledCells;
  final int changedCells;
  const RegisterParse({
    required this.cells,
    required this.problems,
    required this.matchedStudents,
    required this.matchedSessions,
    required this.filledCells,
    required this.changedCells,
  });
}

String _digits(String v) {
  const ar = '٠١٢٣٤٥٦٧٨٩';
  final b = StringBuffer();
  for (final ch in v.split('')) {
    final i = ar.indexOf(ch);
    b.write(i >= 0 ? '$i' : ch);
  }
  return b.toString();
}

AttStatus? _statusOf(String v) {
  final t = v.trim();
  for (final st in AttStatus.values) {
    if (t == st.label || t == st.short || t.toLowerCase() == st.name) return st;
  }
  return null;
}

/// Parses an attendance register .xlsx in the export format: a header row
/// with 'حصة N' columns, then one row per student keyed by registration
/// number, cells holding a status label (حاضر، غائب، متأخر، مبرر، منقطع).
/// Empty cells are left unchanged. Nothing is written here; the caller
/// previews and applies.
RegisterParse parseRegister(Uint8List bytes, Snapshot s) {
  final problems = <String>[];
  final cells = <RegisterCell>[];
  var matchedStudents = 0, matchedSessions = 0, filledCells = 0;
  final book = Excel.decodeBytes(bytes);
  if (book.tables.isEmpty || book.tables.values.first.rows.length < 2) {
    problems.add('الملف فارغ أو بلا صفوف.');
    return RegisterParse(cells: cells, problems: problems, matchedStudents: 0,
        matchedSessions: 0, filledCells: 0, changedCells: 0);
  }
  final sheet = book.tables.values.first;
  final byReg = {for (final st in s.students) st.regNo.trim(): st};
  final byNumber = {for (final x in s.sessions) x.number: x};

  // Header: map column index to a session.
  final colSession = <int, Session>{};
  final header = sheet.rows.first;
  for (var c = 0; c < header.length; c++) {
    final h = _digits(_cell(header[c])).replaceAll(' ', '');
    final m = RegExp(r'^(?:حصة|ح)?(\d+)$').firstMatch(h);
    if (m == null) continue;
    final x = byNumber[int.parse(m.group(1)!)];
    if (x != null) {
      colSession[c] = x;
      matchedSessions++;
    } else {
      problems.add('عمود «حصة ${m.group(1)}» بلا حصة مطابقة في التطبيق، تم تجاهله.');
    }
  }
  if (colSession.isEmpty) {
    problems.add('لم أجد أعمدة حصص («حصة 1»، «حصة 2»…).');
  }

  for (var r = 1; r < sheet.rows.length; r++) {
    final row = sheet.rows[r];
    var reg = row.isNotEmpty ? _cell(row[0]) : '';
    if (reg.endsWith('.0')) reg = reg.substring(0, reg.length - 2);
    if (reg.isEmpty) continue;
    final st = byReg[reg];
    if (st == null) {
      problems.add('سطر ${r + 1}: رقم التسجيل «$reg» غير موجود في قائمة الطلبة.');
      continue;
    }
    matchedStudents++;
    for (final e in colSession.entries) {
      if (e.key >= row.length) continue;
      final v = _cell(row[e.key]);
      if (v.isEmpty) continue;
      filledCells++;
      final status = _statusOf(v);
      if (status == null) {
        problems.add('سطر ${r + 1}، حصة ${e.value.number}: قيمة غير مفهومة «$v».');
        continue;
      }
      cells.add(RegisterCell(st.id, e.value.id, status, status != Calc.statusOf(s, st.id, e.value.id)));
    }
  }
  return RegisterParse(
    cells: cells,
    problems: problems,
    matchedStudents: matchedStudents,
    matchedSessions: matchedSessions,
    filledCells: filledCells,
    changedCells: cells.where((c) => c.changed).length,
  );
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

Uint8List researchXlsx(Snapshot s) {
  final book = Excel.createExcel();
  final sheet = book[book.getDefaultSheet()!];
  sheet.appendRow([
    TextCellValue('الفوج'),
    TextCellValue('رقم التسجيل'),
    TextCellValue('الطالب'),
    TextCellValue('العنوان'),
  ]);
  final sorted = [...s.students]..sort((a, b) {
      final g = a.group.compareTo(b.group);
      return g != 0 ? g : a.regNo.compareTo(b.regNo);
    });
  for (final st in sorted) {
    sheet.appendRow([
      TextCellValue(st.group),
      TextCellValue(st.regNo),
      TextCellValue(st.fullName),
      TextCellValue(st.researchIndex >= 0 && st.researchIndex < s.course.researchTitles.length
          ? s.course.researchTitles[st.researchIndex]
          : ''),
    ]);
  }
  return _encode(book);
}

/// One research-topic assignment parsed from an import file.
class ResearchAssign {
  final String studentId;
  final int researchIndex; // -1 clears the assignment
  final bool changed;
  const ResearchAssign(this.studentId, this.researchIndex, this.changed);
}

/// Result of parsing a research-assignments .xlsx against the current data.
class ResearchParse {
  final List<ResearchAssign> assigns;
  final List<String> problems;
  final int matchedStudents;
  final int rowsWithTitle;
  final int changedCells;
  const ResearchParse({
    required this.assigns,
    required this.problems,
    required this.matchedStudents,
    required this.rowsWithTitle,
    required this.changedCells,
  });
}

/// Parses a research-assignments .xlsx. Preferred format is the app's own
/// export (الفوج، رقم التسجيل، الطالب، العنوان); a header row naming
/// «تسجيل» and «عنوان» pins the columns, and a headerless minimal file
/// (رقم التسجيل، العنوان) is also accepted. An empty title cell clears the
/// student's assignment. Unknown titles are reported, not created. Nothing
/// is written here; the caller previews and applies.
ResearchParse parseResearch(Uint8List bytes, Snapshot s) {
  final problems = <String>[];
  final assigns = <ResearchAssign>[];
  final book = Excel.decodeBytes(bytes);
  if (book.tables.isEmpty || book.tables.values.first.rows.isEmpty) {
    problems.add('الملف فارغ أو بلا صفوف.');
    return ResearchParse(
        assigns: const [],
        problems: problems,
        matchedStudents: 0,
        rowsWithTitle: 0,
        changedCells: 0);
  }
  final sheet = book.tables.values.first;
  final byReg = {for (final st in s.students) st.regNo.trim(): st};
  final titles = s.course.researchTitles;
  final titleIndex = {for (var i = 0; i < titles.length; i++) titles[i].trim(): i};

  var regCol = 1, titleCol = 3, startRow = 1;
  var headerFound = false, titleFound = false;
  final first = sheet.rows.first;
  for (var c = 0; c < first.length; c++) {
    final h = _cell(first[c]);
    if (h.contains('تسجيل')) {
      regCol = c;
      headerFound = true;
    }
    if (h.contains('عنوان') || h.contains('موضوع')) {
      titleCol = c;
      titleFound = true;
    }
  }
  if (headerFound && !titleFound) {
    problems.add('عمود «العنوان» غير موجود في الملف.');
    return ResearchParse(
        assigns: const [],
        problems: problems,
        matchedStudents: 0,
        rowsWithTitle: 0,
        changedCells: 0);
  }
  if (!headerFound) {
    startRow = 0;
    final ncols = first.length;
    if (ncols <= 2) {
      regCol = 0;
      titleCol = ncols - 1;
    } else if (ncols == 3) {
      regCol = 0;
      titleCol = 2;
    }
  }
  var matchedStudents = 0, rowsWithTitle = 0;
  for (var r = startRow; r < sheet.rows.length; r++) {
    final row = sheet.rows[r];
    var reg = regCol < row.length ? _cell(row[regCol]) : '';
    if (reg.endsWith('.0')) reg = reg.substring(0, reg.length - 2);
    if (reg.isEmpty) continue;
    final st = byReg[reg];
    if (st == null) {
      problems.add('سطر ${r + 1}: رقم التسجيل «$reg» غير موجود في قائمة الطلبة.');
      continue;
    }
    matchedStudents++;
    final tv = titleCol < row.length ? _cell(row[titleCol]) : '';
    int idx;
    if (tv.isEmpty) {
      idx = -1;
    } else {
      rowsWithTitle++;
      final i = titleIndex[tv];
      if (i == null) {
        problems.add('سطر ${r + 1}: العنوان «$tv» غير موجود في قائمة العناوين المحفوظة، تم تجاهله.');
        continue;
      }
      idx = i;
    }
    assigns.add(ResearchAssign(st.id, idx, idx != st.researchIndex));
  }
  if (assigns.isEmpty && problems.isEmpty) {
    problems.add('لم أجد تعيينات في الملف. الصيغة: «رقم التسجيل» ثم «العنوان».');
  }
  return ResearchParse(
    assigns: assigns,
    problems: problems,
    matchedStudents: matchedStudents,
    rowsWithTitle: rowsWithTitle,
    changedCells: assigns.where((a) => a.changed).length,
  );
}

/// Saves bytes to a temp file and opens the system share sheet.
Future<void> shareBytes(Uint8List bytes, String filename) async {
  final dir = await getTemporaryDirectory();
  final f = File('${dir.path}/$filename');
  await f.writeAsBytes(bytes, flush: true);
  await SharePlus.instance.share(ShareParams(files: [XFile(f.path)]));
}
