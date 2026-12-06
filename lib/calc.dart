import 'models.dart';

/// Pure grade and attendance logic. Kept free of Flutter so it is unit tested.
class Calc {
  static double weight(AttStatus s) => switch (s) {
        AttStatus.present => 1,
        AttStatus.excused => 1,
        AttStatus.late => 0.5,
        AttStatus.absent => 0,
        AttStatus.dropped => 0,
      };

  /// Status of a student in a session. Unmarked sessions count as present.
  static AttStatus statusOf(Snapshot s, String studentId, String sessionId) =>
      s.attendance[studentId]?[sessionId] ?? AttStatus.present;

  static int count(Snapshot s, String studentId, AttStatus st) => s.sessions
      .where((x) => statusOf(s, studentId, x.id) == st)
      .length;

  /// Attendance rate 0..1, or null when there are no sessions.
  static double? attendanceRate(Snapshot s, String studentId) {
    if (s.sessions.isEmpty) return null;
    var sum = 0.0;
    for (final x in s.sessions) {
      sum += weight(statusOf(s, studentId, x.id));
    }
    return sum / s.sessions.length;
  }

  /// Attendance points out of 2, from the records: 2 x the ratio of
  /// attended sessions (present 1, late half, excused 1, absent/dropped 0).
  /// Null when there are no sessions.
  static double? attendancePoints(Snapshot s, String studentId) {
    final r = attendanceRate(s, studentId);
    return r == null ? null : 2 * r;
  }

  /// Attendance grade out of 20, or null when there are no sessions. The
  /// module average uses the ratio directly (2 points), not this score.
  static double? attendanceScore(Snapshot s, String studentId) {
    final r = attendanceRate(s, studentId);
    return r == null ? null : r * 20;
  }

  /// Maximum of each criterion: research 6, exam 1 5, exam 2 5,
  /// participation 2, attendance 2. Marks are entered directly on each
  /// criterion's own scale; attendance is never entered, it comes from the
  /// attendance records.
  static const criteriaMax = [6.0, 5.0, 5.0, 2.0, 2.0];

  /// Module mark out of 20: the plain sum of the four entered criteria plus
  /// the attendance points. Null until every criterion has a value.
  static double? average(Snapshot s, String studentId) {
    final g = s.grades[studentId] ?? const ManualGrades();
    final att = attendancePoints(s, studentId);
    if (!g.complete || att == null) return null;
    return g.research! + g.exam1! + g.exam2! + g.participation! + att;
  }

  static String statusLabel(double? avg) {
    if (avg == null) return 'قيد الرصد';
    return avg >= 10 ? 'ناجح' : 'استدراك';
  }

  static bool validGrade(double? v, double max) => v == null || (v >= 0 && v <= max);

  /// Class-wide attendance rate, null when nothing to measure.
  static double? classAttendance(Snapshot s) {
    if (s.students.isEmpty || s.sessions.isEmpty) return null;
    var sum = 0.0;
    for (final st in s.students) {
      sum += attendanceRate(s, st.id) ?? 0;
    }
    return sum / s.students.length;
  }

  static double? classAverage(Snapshot s) {
    final vals = <double>[];
    for (final st in s.students) {
      final a = average(s, st.id);
      if (a != null) vals.add(a);
    }
    if (vals.isEmpty) return null;
    return vals.reduce((a, b) => a + b) / vals.length;
  }

  /// Mean of each of the five criteria across students that have a value,
  /// each on its own scale (criteriaMax). Order: research, exam1, exam2,
  /// participation, attendance.
  static List<double> criteriaMeans(Snapshot s) {
    double mean(List<double> v) =>
        v.isEmpty ? 0 : v.reduce((a, b) => a + b) / v.length;
    final r = <double>[], e1 = <double>[], e2 = <double>[], p = <double>[], a = <double>[];
    for (final st in s.students) {
      final g = s.grades[st.id];
      if (g?.research != null) r.add(g!.research!);
      if (g?.exam1 != null) e1.add(g!.exam1!);
      if (g?.exam2 != null) e2.add(g!.exam2!);
      if (g?.participation != null) p.add(g!.participation!);
      final att = attendancePoints(s, st.id);
      if (att != null) a.add(att);
    }
    return [mean(r), mean(e1), mean(e2), mean(p), mean(a)];
  }

  /// Students needing attention: 3+ absences or an average under 10.
  static List<String> alerts(Snapshot s) {
    final out = <String>[];
    for (final st in s.students) {
      final abs = count(s, st.id, AttStatus.absent);
      final avg = average(s, st.id);
      if (abs >= 3) out.add('${st.fullName}: $abs غيابات');
      if (avg != null && avg < 10) {
        out.add('${st.fullName}: معدل ${avg.toStringAsFixed(2)}');
      }
    }
    return out;
  }

  static String fmt(double? v) => v == null ? '—' : v.toStringAsFixed(2);
  /// Automatic title distribution. Returns the new research list: assignments
  /// already started or graded are kept; every other student gets one
  /// individual research, titles handed out in turn within each فوج (sorted
  /// by registration number) so groups get the same even spread.
  static List<Research> distributeResearches(Snapshot s, {int Function()? seed}) {
    final titles = s.course.researchTitles;
    if (titles.isEmpty) return s.course.researches;
    final kept = [
      for (final r in s.course.researches)
        if (r.status != ResStatus.notStarted || r.mark != null) r
    ];
    final taken = {for (final r in kept) ...r.studentIds};
    final groups = <String, List<Student>>{};
    for (final st in s.students) {
      groups.putIfAbsent(st.group.trim(), () => []).add(st);
    }
    final keys = groups.keys.toList()..sort();
    final out = [...kept];
    var n = 0;
    for (final g in keys) {
      final list = groups[g]!..sort((a, b) => a.regNo.compareTo(b.regNo));
      for (var i = 0; i < list.length; i++) {
        if (taken.contains(list[i].id)) continue;
        out.add(Research(
          id: 'a${DateTime.now().microsecondsSinceEpoch}_${n++}',
          title: titles[i % titles.length],
          group: g,
          studentIds: [list[i].id],
        ));
      }
    }
    return out;
  }

  /// The research a student belongs to, or null.
  static Research? researchOfStudent(Snapshot s, String studentId) {
    for (final r in s.course.researches) {
      if (r.studentIds.contains(studentId)) return r;
    }
    return null;
  }
}
