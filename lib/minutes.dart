import 'calc.dart';
import 'models.dart';
import 'scope.dart';
import 'structure.dart';

/// The محضر he approved, as data: the republic and the university at the top,
/// the module's own fields under it, the marks table, the totals, and the two
/// signatures at the foot. One محضر is one فوج, which is how it is filed.
class Minutes {
  const Minutes({
    required this.snap,
    required this.course,
    required this.structure,
    required this.teacherName,
    required this.date,
    required this.group,
  });

  final Snapshot snap;
  final Course course;
  final UniStructure structure;
  final String teacherName;
  final DateTime date;
  final String group;

  /// Every فوج in the roster, in the order the sheet shows them.
  static List<String> groupsOf(Snapshot snap) {
    final keys = <String>{};
    for (final s in snap.students) {
      final k = studentGroupKeyOf(s.group);
      keys.add(k.isEmpty ? 'بلا فوج' : k);
    }
    final list = keys.toList()..sort();
    return list;
  }

  /// The roster of this محضر: his group only, by registration number.
  List<Student> get rows {
    final out = <Student>[];
    for (final s in snap.students) {
      final k = studentGroupKeyOf(s.group);
      if ((k.isEmpty ? 'بلا فوج' : k) == group) out.add(s);
    }
    out.sort((a, b) => a.regNo.compareTo(b.regNo));
    return out;
  }

  /// The academic year the date falls in: a year starts in September.
  String get academicYear {
    final start = date.month >= 9 ? date.year : date.year - 1;
    return '$start/${start + 1}';
  }

  String get facultyName => structure.faculty(course.facultyId)?.name ?? '';
  String get departmentName => structure.department(course.departmentId)?.name ?? '';
  String get universityName => structure.university;

  String get dateText =>
      '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';

  String markOf(Student s) {
    final avg = Calc.average(snap, s.id);
    return avg == null ? '—' : avg.toStringAsFixed(2);
  }

  /// غياب when he missed a session, غياب مبرر when every miss was justified.
  String noteOf(Student s) {
    if (Calc.count(snap, s.id, AttStatus.absent) > 0) return 'غياب';
    if (Calc.count(snap, s.id, AttStatus.excused) > 0) return 'غياب مبرر';
    return '';
  }

  int get passed {
    var n = 0;
    for (final s in rows) {
      final avg = Calc.average(snap, s.id);
      if (avg != null && avg >= 10) n++;
    }
    return n;
  }

  int get failed {
    var n = 0;
    for (final s in rows) {
      final avg = Calc.average(snap, s.id);
      if (avg != null && avg < 10) n++;
    }
    return n;
  }

  /// Students the sheet cannot judge yet: no complete marks, or no attendance
  /// record to compute from. They are counted on the sheet, never guessed at,
  /// so the four numbers add up to the roster.
  int get ungraded => rows.length - passed - failed;

  String get mean {
    var sum = 0.0;
    var n = 0;
    for (final s in rows) {
      final avg = Calc.average(snap, s.id);
      if (avg == null) continue;
      sum += avg;
      n++;
    }
    return n == 0 ? '—' : (sum / n).toStringAsFixed(2);
  }
}
