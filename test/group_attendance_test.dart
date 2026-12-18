import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq_app/app_state.dart';
import 'package:rafiq_app/calc.dart';
import 'package:rafiq_app/models.dart';
import 'package:rafiq_app/store.dart';

void main() {
  test('a session counts only for the group it was held for', () async {
    final store = MemoryStore(Snapshot(
      course: const Course(portalCode: 'abc12345'),
      students: const [
        Student(id: 'a', regNo: '1', firstName: 'أمين', lastName: 'بن عيسى', group: 'فوج 1'),
        Student(id: 'b', regNo: '2', firstName: 'سارة', lastName: 'حداد', group: 'فوج 2'),
      ],
    ));
    final app = AppState(store);
    await store.addSession(const Session(id: '', number: 1, date: '2026-12-01', groups: ['فوج 1']));
    await store.addSession(const Session(id: '', number: 2, date: '2026-12-02', groups: ['فوج 1']));
    await store.addSession(const Session(id: '', number: 3, date: '2026-12-03', groups: ['فوج 2']));
    final s = app.snap;
    final g1 = Calc.sessionsOf(s, 'a');
    final g2 = Calc.sessionsOf(s, 'b');
    expect(g1.map((x) => x.number), [1, 2]);
    expect(g2.map((x) => x.number), [3]);

    // Absent from his own two sessions, never part of فوج 2's class.
    await store.setAttendance('a', g1[0].id, AttStatus.absent);
    await store.setAttendance('a', g1[1].id, AttStatus.present);
    expect(Calc.attendanceRate(app.snap, 'a'), 0.5);
    expect(Calc.attendancePoints(app.snap, 'a'), 1.0);

    // His record lists his own sessions only.
    final rec = portalRecord(app.snap, s.students[0]);
    expect((rec['sessions'] as Map<String, String>).keys.toList()..sort(), ['1', '2']);
  });

  test('a session with no group still counts for everyone', () async {
    final store = MemoryStore(Snapshot(
      course: const Course(portalCode: 'abc12345'),
      students: const [
        Student(id: 'a', regNo: '1', firstName: 'أمين', lastName: 'بن عيسى', group: 'فوج 1'),
        Student(id: 'b', regNo: '2', firstName: 'سارة', lastName: 'حداد', group: 'فوج 2'),
      ],
    ));
    final app = AppState(store);
    await store.addSession(const Session(id: '', number: 1, date: '2026-12-01'));
    final s = app.snap;
    expect(Calc.sessionsOf(s, 'a').length, 1);
    expect(Calc.sessionsOf(s, 'b').length, 1);
  });
}
