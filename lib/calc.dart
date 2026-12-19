import 'models.dart';
import 'scope.dart';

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

  /// A session counts for a student only when it belongs to his group: a
  /// session held for فوج 2 is not his class, so his absence from it is not
  /// an absence and his presence there is not a presence. Sessions recorded
  /// before groups existed carry no group and still count for everyone, and
  /// a student with no group on his row cannot be scoped, so everything
  /// counts for him.
  static bool sessionCounts(Snapshot s, String studentId, Session x) {
    if (x.groups.isEmpty) return true;
    String key = '';
    for (final st in s.students) {
      if (st.id == studentId) {
        // The same reduction the roster and the sessions use: «فوج 7 ·
        // مجموعة 2» is فوج 7 here, exactly as it is on the students screen and
        // in the session list. A second reduction made his attendance points
        // vanish while his group card still listed him.
        key = studentGroupKeyOf(st.group);
        break;
      }
    }
    if (key.isEmpty) return true;
    return x.inGroup(key);
  }

  /// The sessions that are this student's own class.
  static List<Session> sessionsOf(Snapshot s, String studentId) =>
      [for (final x in s.sessions) if (sessionCounts(s, studentId, x)) x];

  static int count(Snapshot s, String studentId, AttStatus st) => sessionsOf(s, studentId)
      .where((x) => statusOf(s, studentId, x.id) == st)
      .length;

  /// Attendance rate 0..1, or null when there are no sessions for him.
  static double? attendanceRate(Snapshot s, String studentId) {
    final mine = sessionsOf(s, studentId);
    if (mine.isEmpty) return null;
    var sum = 0.0;
    for (final x in mine) {
      sum += weight(statusOf(s, studentId, x.id));
    }
    return sum / mine.length;
  }

  /// Attendance points out of 2, from the records: 2 x the ratio of
  /// attended sessions (present 1, late half, excused 1, absent/dropped 0).
  /// Null when there are no sessions.
  static double? attendancePoints(Snapshot s, String studentId) {
    final r = attendanceRate(s, studentId);
    return r == null ? null : 2 * r;
  }

  /// What the marks sheet says about attendance: the automatic points, or a
  /// plain note when there is nothing to compute from. It never turns a
  /// missing record into a zero, and it never shows a bare dash without
  /// saying why.
  static String attendanceNote(Snapshot s, String studentId) {
    final p = attendancePoints(s, studentId);
    if (p != null) return '${fmt(p)} من 2 (تلقائية)';
    if (s.sessions.isEmpty) return 'لا حصص مسجّلة بعد';
    return 'لا حصة لهذا الفوج بعد';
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
  /// The module's students by their own group, each list in registration
  /// order, which is the order topics are handed out in.
  static Map<String, List<Student>> groupsOf(Snapshot s) {
    final out = <String, List<Student>>{};
    for (final st in s.students) {
      if (st.group.trim().isEmpty) continue;
      out.putIfAbsent(st.group.trim(), () => []).add(st);
    }
    for (final g in out.keys) {
      out[g]!.sort((a, b) => a.regNo.compareTo(b.regNo));
    }
    return out;
  }

  /// One group's teams: the students in registration order, three at a time. A
  /// last team of two stays a team of two; a single student left over joins the
  /// team before him rather than working alone.
  static List<List<Student>> teamsOf(List<Student> group) {
    final sorted = [...group]..sort((a, b) => a.regNo.compareTo(b.regNo));
    final out = <List<Student>>[];
    for (var i = 0; i < sorted.length; i += 3) {
      final end = i + 3 > sorted.length ? sorted.length : i + 3;
      out.add(sorted.sublist(i, end));
    }
    if (out.length > 1 && out.last.length == 1) {
      out[out.length - 2].add(out.removeLast().first);
    }
    return out;
  }

  /// The topic a team takes: the list in order over the group's teams, and back
  /// to the first topic when the teams outnumber the topics.
  static int teamTopicIndex(int teamIndex, int topicCount) =>
      topicCount <= 0 ? 0 : teamIndex % topicCount;

  /// How many teams of the group end up on the same topic.
  static int teamsOnTopic(List<List<Student>> teams, int topicCount, int topicIndex) {
    if (topicCount <= 0) return 0;
    var n = 0;
    for (var i = 0; i < teams.length; i++) {
      if (teamTopicIndex(i, topicCount) == topicIndex) n++;
    }
    return n;
  }

  /// The topic one student's team carries, the team itself, and how many teams
  /// of his group share that topic.
  static ({Topic topic, int sharedTeams, List<Student> team})? topicOfStudent(Snapshot s, String studentId) {
    final topics = s.course.topics;
    if (topics.isEmpty) return null;
    for (final entry in groupsOf(s).entries) {
      final teams = teamsOf(entry.value);
      for (var ti = 0; ti < teams.length; ti++) {
        if (!teams[ti].any((st) => st.id == studentId)) continue;
        final i = teamTopicIndex(ti, topics.length);
        return (
          topic: topics[i],
          sharedTeams: teamsOnTopic(teams, topics.length, i),
          team: teams[ti],
        );
      }
    }
    return null;
  }

  static List<Research> distributeResearches(Snapshot s, {int Function()? seed}) {
    final topics = s.course.topics.isNotEmpty
        ? s.course.topics
        : [for (final t in s.course.researchTitles) Topic(title: t)];
    if (topics.isEmpty) return s.course.researches;
    final kept = [
      for (final r in s.course.researches)
        if (r.status != ResStatus.notStarted || r.mark != null) r
    ];
    final taken = {for (final r in kept) ...r.studentIds};
    final groups = groupsOf(s);
    final keys = groups.keys.toList()..sort();
    final out = [...kept];
    var n = 0;
    for (final g in keys) {
      final teams = teamsOf(groups[g]!);
      for (var ti0 = 0; ti0 < teams.length; ti0++) {
        final members = [for (final st in teams[ti0]) if (!taken.contains(st.id)) st];
        if (members.isEmpty) continue;
        final ti = teamTopicIndex(ti0, topics.length);
        out.add(Research(
          id: 'a${DateTime.now().microsecondsSinceEpoch}_${n++}',
          title: topics[ti].title,
          group: g,
          studentIds: [for (final st in members) st.id],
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
