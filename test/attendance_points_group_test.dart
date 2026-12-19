import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq_app/calc.dart';
import 'package:rafiq_app/models.dart';

/// A student whose group label carries a subgroup, «فوج 7 · مجموعة 2», is in
/// فوج 7 for every other screen. His attendance points must follow the same
/// group, or the marks sheet shows «-» where the roster shows فوج 7.
void main() {
  Snapshot snap({List<String> sessionGroups = const ['فوج 7']}) => Snapshot(
        students: const [
          Student(id: 'a', regNo: '1', firstName: 'ريهام', lastName: 'رداوي', group: 'فوج 7 · مجموعة 2'),
          Student(id: 'b', regNo: '2', firstName: 'آية', lastName: 'فالي', group: 'فوج 7'),
        ],
        sessions: [
          Session(id: 's1', number: 1, date: '2026-12-01', groups: sessionGroups),
          Session(id: 's2', number: 2, date: '2026-12-02', groups: sessionGroups),
        ],
      );

  test('a subgroup student counts the sessions of his own group', () {
    final s = snap();
    expect(Calc.sessionsOf(s, 'a').length, 2);
    expect(Calc.attendancePoints(s, 'a'), 2.0);
  });

  test('a plain group student still counts them', () {
    final s = snap();
    expect(Calc.attendancePoints(s, 'b'), 2.0);
  });

  test('a student of another group counts nothing', () {
    final s = Snapshot(
      students: const [Student(id: 'c', regNo: '3', firstName: 'x', lastName: 'y', group: 'فوج 4')],
      sessions: [Session(id: 's1', number: 1, date: '2026-12-01', groups: const ['فوج 7'])],
    );
    expect(Calc.attendancePoints(s, 'c'), isNull);
  });

  test('no sessions at all stays null, not zero', () {
    final s = Snapshot(
      students: const [Student(id: 'a', regNo: '1', firstName: 'x', lastName: 'y', group: 'فوج 7')],
    );
    expect(Calc.attendancePoints(s, 'a'), isNull);
  });

  test('an absence still costs points', () {
    final s = Snapshot(
      students: const [Student(id: 'a', regNo: '1', firstName: 'x', lastName: 'y', group: 'فوج 7 · مجموعة 2')],
      sessions: [
        Session(id: 's1', number: 1, date: '2026-12-01', groups: const ['فوج 7']),
        Session(id: 's2', number: 2, date: '2026-12-02', groups: const ['فوج 7']),
      ],
      attendance: {
        'a': {'s1': AttStatus.absent},
      },
    );
    expect(Calc.attendancePoints(s, 'a'), 1.0);
  });

  test('the sheet says why when there is nothing to compute', () {
    final none = Snapshot(
      students: const [Student(id: 'a', regNo: '1', firstName: 'x', lastName: 'y', group: 'فوج 7')],
    );
    expect(Calc.attendanceNote(none, 'a'), 'لا حصص مسجّلة بعد');

    final otherGroup = Snapshot(
      students: const [Student(id: 'a', regNo: '1', firstName: 'x', lastName: 'y', group: 'فوج 7')],
      sessions: [Session(id: 's1', number: 1, date: '2026-12-01', groups: const ['فوج 4'])],
    );
    expect(Calc.attendanceNote(otherGroup, 'a'), 'لا حصة لهذا الفوج بعد');

    final mine = snap();
    expect(Calc.attendanceNote(mine, 'a'), '2.00 من 2 (تلقائية)');
  });
}
