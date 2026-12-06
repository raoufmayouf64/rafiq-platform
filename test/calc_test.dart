import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq_app/calc.dart';
import 'package:rafiq_app/models.dart';
import 'package:rafiq_app/store.dart';

Snapshot make({
  Map<String, Map<String, AttStatus>> att = const {},
  Map<String, ManualGrades> grades = const {},
}) =>
    Snapshot(
      students: const [
        Student(id: 'a', regNo: '1', firstName: 'سارة', lastName: 'حداد', group: 'ف1'),
        Student(id: 'b', regNo: '2', firstName: 'أمين', lastName: 'بن عيسى', group: 'ف1'),
      ],
      sessions: const [
        Session(id: 's1', number: 1, date: '2026-01-01'),
        Session(id: 's2', number: 2, date: '2026-01-08'),
        Session(id: 's3', number: 3, date: '2026-01-15'),
        Session(id: 's4', number: 4, date: '2026-01-22'),
      ],
      attendance: att,
      grades: grades,
    );

void main() {
  group('attendance', () {
    test('unmarked sessions count as present', () {
      final s = make();
      expect(Calc.attendanceRate(s, 'a'), 1.0);
      expect(Calc.attendanceScore(s, 'a'), 20.0);
    });

    test('weights: absent 0, late half, excused full, dropped 0', () {
      final s = make(att: {
        'a': {
          's1': AttStatus.absent,
          's2': AttStatus.late,
          's3': AttStatus.excused,
          's4': AttStatus.dropped,
        }
      });
      // (0 + 0.5 + 1 + 0) / 4 = 0.375 -> 7.5 / 20
      expect(Calc.attendanceScore(s, 'a'), closeTo(7.5, 1e-9));
    });

    test('no sessions gives null', () {
      expect(Calc.attendanceScore(const Snapshot(), 'a'), isNull);
    });

    test('status cycles through all five and wraps', () {
      var st = AttStatus.present;
      final seen = <AttStatus>[];
      for (var i = 0; i < 5; i++) {
        seen.add(st);
        st = st.next;
      }
      expect(seen.toSet().length, 5);
      expect(st, AttStatus.present);
    });
  });

  group('grades', () {
    test('average needs all four manual grades', () {
      final s = make(grades: {'a': const ManualGrades(research: 10, exam1: 10)});
      expect(Calc.average(s, 'a'), isNull);
      expect(Calc.statusLabel(null), 'قيد الرصد');
    });

    test('weights sum to 20', () {
      expect(Calc.criteriaWeights.reduce((a, b) => a + b), 20.0);
    });

    test('average is weighted: research 6, exams 5+5, participation+attendance 4', () {
      final s = make(grades: {
        'a': const ManualGrades(research: 14, exam1: 12, exam2: 10, participation: 15)
      });
      // attendance 20 -> (6*14 + 5*12 + 5*10 + 4*(15+20)/2) / 20
      //                = (84 + 60 + 50 + 70) / 20 = 13.20
      expect(Calc.average(s, 'a'), closeTo(13.2, 1e-9));
      expect(Calc.statusLabel(13.2), 'ناجح');
      expect(Calc.statusLabel(9.99), 'استدراك');
      expect(Calc.statusLabel(10), 'ناجح');
    });

    test('attendance contributes exactly its 2 points from the records', () {
      // Same four manual marks (10 each = 8 weighted points), attendance
      // full vs all absent: only the 2 attendance points move.
      final full = make(grades: {
        'a': const ManualGrades(research: 10, exam1: 10, exam2: 10, participation: 10)
      });
      final none = make(att: {
        'a': {'s1': AttStatus.absent, 's2': AttStatus.absent, 's3': AttStatus.absent, 's4': AttStatus.absent}
      }, grades: {
        'a': const ManualGrades(research: 10, exam1: 10, exam2: 10, participation: 10)
      });
      expect(Calc.average(full, 'a'), closeTo(11, 1e-9)); // 9 + 2x(4/4)
      expect(Calc.average(none, 'a'), closeTo(9, 1e-9)); // 9 + 2x(0/4)
    });

    test('range validation is 0..20 inclusive', () {
      expect(Calc.validGrade(0), isTrue);
      expect(Calc.validGrade(20), isTrue);
      expect(Calc.validGrade(20.01), isFalse);
      expect(Calc.validGrade(-0.5), isFalse);
      expect(Calc.validGrade(null), isTrue);
    });

    test('alerts flag 3+ absences and averages under 10', () {
      final s = make(att: {
        'b': {'s1': AttStatus.absent, 's2': AttStatus.absent, 's3': AttStatus.absent}
      }, grades: {
        'b': const ManualGrades(research: 2, exam1: 2, exam2: 2, participation: 2)
      });
      final a = Calc.alerts(s);
      expect(a.any((e) => e.contains('3 غيابات')), isTrue);
      expect(a.any((e) => e.contains('معدل')), isTrue);
      expect(a.any((e) => e.contains('حداد')), isFalse);
    });
  });

  group('portal projection', () {
    test('contains no email, phone, registration number or full name', () {
      const st = Student(
          id: 'a', regNo: '20241001', firstName: 'سارة', lastName: 'حداد',
          group: 'ف1', email: 'x@y.z', phone: '0555');
      final rec = portalRecord(make(), st);
      final text = rec.toString();
      expect(text.contains('x@y.z'), isFalse);
      expect(text.contains('0555'), isFalse);
      expect(text.contains('20241001'), isFalse);
      expect(text.contains('حداد'), isFalse);
      expect(rec['firstName'], 'سارة');
      expect((rec['sessions'] as Map).length, 4);
    });

    test('reg key normalisation', () {
      expect(Student.regKeyOf(' 2024/10 01 '), '2024_1001');
    });
  });

  group('MemoryStore', () {
    test('delete session removes its marks; delete student cascades', () async {
      final store = MemoryStore();
      await store.replaceStudents(const [
        Student(id: '', regNo: '1', firstName: 'a', lastName: 'b'),
      ], replace: true);
      await store.addSession(const Session(id: '', number: 1, date: '2026-01-01'));
      final snap = await store.watch().first;
      final stId = snap.students.first.id;
      final sId = snap.sessions.first.id;
      await store.setAttendance(stId, sId, AttStatus.absent);
      await store.saveGrades(stId, const ManualGrades(research: 5));
      var s2 = await store.watch().first;
      expect(s2.attendance[stId]![sId], AttStatus.absent);
      await store.deleteSession(sId);
      s2 = await store.watch().first;
      expect(s2.attendance[stId]!.isEmpty, isTrue);
      await store.deleteStudent(stId);
      s2 = await store.watch().first;
      expect(s2.students, isEmpty);
      expect(s2.grades, isEmpty);
    });
  });
}
