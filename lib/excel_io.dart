import 'dart:io';
import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'calc.dart';
import 'models.dart';

String _cell(Data? d) => d?.value?.toString().trim() ?? '';

/// Parses students from an .xlsx roster.
///
/// Two shapes are accepted. A plain table carries one student per row and a
/// column per field, found by its header text (رقم التسجيل، اللقب، الاسم، الفوج،
/// التخصص، السنة); the old fixed order is only a fallback. A university
/// attendance sheet carries several title rows above its header and states the
/// group once for the whole sheet («الفوج : السابع»), sometimes with a
/// subgroup («المجموعة : الثانية»).
///
/// A row whose registration number is not plausible is not a student, and a row
/// with no group at all is skipped and counted: the group is what ties the
/// student to his module.
class StudentsParse {
  final List<Student> students;
  final int skippedNoGroup;

  /// The group a sheet states once above its header, e.g. «فوج 7 · مجموعة 2».
  final String sheetGroup;
  const StudentsParse(this.students, this.skippedNoGroup, [this.sheetGroup = '']);
}

/// Arabic text folded for matching: no diacritics, one alef, one teh marbuta,
/// one alef maqsura, single spaces.
String _flat(String s) {
  var t = s.replaceAll(RegExp(r'[\u064B-\u0652\u0640]'), '');
  t = t.replaceAll(RegExp('[أإآ]'), 'ا').replaceAll('ة', 'ه').replaceAll('ى', 'ي');
  return t.replaceAll(RegExp(r'\s+'), ' ').trim();
}

const _ordinals = <String, String>{
  'اول': '1', 'حادي': '1', 'ثاني': '2', 'ثالث': '3', 'رابع': '4', 'خامس': '5',
  'سادس': '6', 'سابع': '7', 'ثامن': '8', 'تاسع': '9', 'عاشر': '10',
};

/// The number a group is named by: a digit when there is one, otherwise the
/// ordinal word («السابع» is 7). Null when it names no number at all.
String? _numberIn(String s) {
  final t = _flat(s);
  final d = RegExp(r'\d+').firstMatch(t)?.group(0);
  if (d != null) return d.replaceFirst(RegExp(r'^0+(?=.)'), '');
  for (final e in _ordinals.entries) {
    if (t.contains(e.key)) return e.value;
  }
  return null;
}

/// Reads the value a line gives to [word], e.g. «الفوج» in
/// «المجموعة : الثانية ======== الفوج : السابع». The value stops at the other
/// label, so one label never swallows the other.
String _valueAfter(String text, String word) {
  final t = _flat(text);
  final i = t.indexOf(word);
  if (i < 0) return '';
  var rest = t.substring(i + word.length);
  rest = rest.replaceFirst(RegExp(r'^\s*[:：\-–]*\s*'), '');
  rest = rest.replaceAll(RegExp(r'[=\-_*]+'), ' ').trim();
  for (final other in const ['الفوج', 'المجموعه']) {
    if (other == word) continue;
    final j = rest.indexOf(other);
    if (j > 0) rest = rest.substring(0, j).trim();
  }
  return rest;
}

/// Where each field sits, once the header row is found.
class _Fields {
  int row = -1;
  int reg = -1;
  int last = -1;
  int first = -1;
  int group = -1;
  int spec = -1;
  int year = -1;
}

/// Finds the header row by its own words, so a sheet with an extra leading
/// column or a different column order still imports.
_Fields? _fieldsOf(List<List<Data?>> rows) {
  final limit = rows.length < 40 ? rows.length : 40;
  for (var r = 0; r < limit; r++) {
    final cells = [for (final d in rows[r]) _flat(_cell(d))];
    var reg = -1, last = -1, first = -1;
    for (var c = 0; c < cells.length; c++) {
      final t = cells[c];
      if (t.isEmpty) continue;
      if (reg < 0 && t.contains('التسجيل')) reg = c;
      if (last < 0 && t.contains('اللقب')) last = c;
      if (first < 0 && t.contains('الاسم')) first = c;
    }
    if (reg < 0 || last < 0 || first < 0) continue;
    final f = _Fields()
      ..row = r
      ..reg = reg
      ..last = last
      ..first = first;
    for (var c = 0; c < cells.length; c++) {
      final t = cells[c];
      if (t.isEmpty) continue;
      if (f.group < 0 && t.contains('الفوج')) f.group = c;
      if (f.spec < 0 && t.contains('التخصص')) f.spec = c;
      if (f.year < 0 && t.contains('السنه')) f.year = c;
    }
    return f;
  }
  return null;
}

/// A registration number a student row can carry: digits, at least four of
/// them, and no Arabic word («يوم:» and title rows are not students).
bool _plausibleReg(String v) {
  final t = v.replaceAll(RegExp(r'\s'), '');
  if (t.isEmpty) return false;
  if (!RegExp(r'^[0-9A-Za-z/\-.]+$').hasMatch(t)) return false;
  return RegExp(r'\d').allMatches(t).length >= 4;
}

StudentsParse parseStudents(Uint8List bytes) {
  final book = Excel.decodeBytes(bytes);
  if (book.tables.isEmpty) return const StudentsParse([], 0);
  final sheet = book.tables.values.first;
  final rows = sheet.rows;
  final fields = _fieldsOf(rows);

  // The group a sheet states once above its header.
  var sheetGroup = '';
  if (fields != null) {
    for (var r = 0; r < fields.row; r++) {
      for (final d in rows[r]) {
        final t = _flat(_cell(d));
        if (!t.contains('الفوج')) continue;
        final g = _valueAfter(t, 'الفوج');
        if (g.isEmpty) continue;
        final n = _numberIn(g);
        sheetGroup = 'فوج ${n ?? g}';
        final sub = _valueAfter(t, 'المجموعه');
        if (sub.isNotEmpty) sheetGroup = '$sheetGroup · مجموعة ${_numberIn(sub) ?? sub}';
      }
    }
  }

  final out = <Student>[];
  var skipped = 0;
  final start = fields == null ? 0 : fields.row + 1;
  for (var r = start; r < rows.length; r++) {
    final row = rows[r];
    String at(int i) => (i >= 0 && i < row.length) ? _cell(row[i]) : '';
    final reg = fields == null ? at(0) : at(fields.reg);
    if (reg.isEmpty) continue;
    if (fields == null) {
      final looksLikeHeader = r == 0 && RegExp(r'[^\d/\-\s.]').hasMatch(reg) && reg.length > 3;
      if (looksLikeHeader) continue;
    } else if (!_plausibleReg(reg)) {
      continue;
    }
    final columnGroup = fields == null ? at(3) : at(fields.group);
    final group = columnGroup.isNotEmpty ? columnGroup : sheetGroup;
    if (group.isEmpty) {
      skipped++;
      continue;
    }
    out.add(Student(
      id: '',
      regNo: reg.endsWith('.0') ? reg.substring(0, reg.length - 2) : reg,
      lastName: fields == null ? at(1) : at(fields.last),
      firstName: fields == null ? at(2) : at(fields.first),
      group: group,
      specialty: fields == null ? at(4) : at(fields.spec),
      year: fields == null ? at(5) : at(fields.year),
    ));
  }
  return StudentsParse(out, skipped, sheetGroup);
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
/// True for a legacy .xls workbook (BIFF8 inside an OLE2 compound file).
/// This app cannot read that container, so the import refuses it by name.
bool isLegacyXls(Uint8List bytes) =>
    bytes.length >= 8 &&
    bytes[0] == 0xD0 && bytes[1] == 0xCF && bytes[2] == 0x11 && bytes[3] == 0xE0 &&
    bytes[4] == 0xA1 && bytes[5] == 0xB1 && bytes[6] == 0x1A && bytes[7] == 0xE1;

/// True for a zip container, which is what a modern .xlsx actually is.
bool isZip(Uint8List bytes) =>
    bytes.length >= 4 &&
    bytes[0] == 0x50 && bytes[1] == 0x4B &&
    (bytes[2] == 0x03 || bytes[2] == 0x05 || bytes[2] == 0x07) &&
    (bytes[3] == 0x04 || bytes[3] == 0x06 || bytes[3] == 0x08);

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
      // A cell is filled only where the session was this student's class.
      for (final x in s.sessions)
        TextCellValue(Calc.sessionCounts(s, st.id, x) ? Calc.statusOf(s, st.id, x.id).label : ''),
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


Uint8List researchesXlsx(Snapshot s) {
  final book = Excel.createExcel();
  final sheet = book[book.getDefaultSheet()!];
  sheet.appendRow([
    for (final h in [
      'الفوج', 'عنوان البحث', 'الطلبة', 'تاريخ التسليم', 'الحالة', 'العلامة /6'
    ])
      TextCellValue(h)
  ]);
  final byId = {for (final st in s.students) st.id: st};
  String fmtDue(String d) {
    if (d.length != 10) return d;
    return '${d.substring(8, 10)}/${d.substring(5, 7)}/${d.substring(0, 4)}';
  }
  final sorted = [...s.course.researches]
    ..sort((a, b) {
      final g = a.group.compareTo(b.group);
      return g != 0 ? g : a.title.compareTo(b.title);
    });
  for (final r in sorted) {
    final team = r.studentIds
        .map((id) => byId[id]?.fullName ?? '')
        .where((n) => n.isNotEmpty)
        .join('، ');
    sheet.appendRow([
      TextCellValue(r.group),
      TextCellValue(r.title),
      TextCellValue(team),
      TextCellValue(fmtDue(r.due)),
      TextCellValue(r.status.label),
      r.mark == null
          ? TextCellValue('')
          : DoubleCellValue(double.parse(r.mark!.toStringAsFixed(2))),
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

