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

  /// Attendance grade out of 20, or null when there are no sessions. The
  /// module average uses the ratio directly (2 points), not this score.
  static double? attendanceScore(Snapshot s, String studentId) {
    final r = attendanceRate(s, studentId);
    return r == null ? null : r * 20;
  }

  /// Weight of each criterion out of 20: research 6, exam 1 5, exam 2 5,
  /// participation 2, attendance 2. Attendance is not entered by hand; it
  /// comes from the attendance records.
  static const criteriaWeights = [6.0, 5.0, 5.0, 2.0, 2.0];

  /// Module average out of 20: research x6/20 + exam1 x5/20 + exam2 x5/20 +
  /// participation x2/20 + 2 x attendance ratio. The ratio counts a present
  /// session 1, late 1/2, excused 1, absent or dropped 0 (unmarked counts as
  /// present). Null until every criterion has a value.
  static double? average(Snapshot s, String studentId) {
    final g = s.grades[studentId] ?? const ManualGrades();
    final rate = attendanceRate(s, studentId);
    if (!g.complete || rate == null) return null;
    return (6 * g.research! + 5 * g.exam1! + 5 * g.exam2! + 2 * g.participation!) / 20 +
        2 * rate;
  }

  static String statusLabel(double? avg) {
    if (avg == null) return 'قيد الرصد';
    return avg >= 10 ? 'ناجح' : 'استدراك';
  }

  static bool validGrade(double? v) => v == null || (v >= 0 && v <= 20);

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

  /// Mean of each of the five criteria across students that have a value.
  /// Order: research, exam1, exam2, participation, attendance.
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
      final att = attendanceScore(s, st.id);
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
}
