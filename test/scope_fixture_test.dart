import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq_app/calc.dart';
import 'package:rafiq_app/models.dart';
import 'package:rafiq_app/scope.dart';

/// Fixtures for the strict read switch: what a teacher may read once the
/// assignment decides it. Nothing here touches Firebase, and nothing here
/// flips a read - these are the proofs the switch is safe.
Student st(String id, String group) =>
    Student(id: id, regNo: 'reg$id', firstName: 'ط$id', lastName: 'ب', group: group);

Snapshot fixture() => Snapshot(
      course: Course(
        name: 'مدخل الى علم المكتبات',
        researches: [
          Research(id: 'r1', title: 'بحث أ', group: '1', studentIds: const ['s1']),
          Research(id: 'r4', title: 'بحث ب', group: '4', studentIds: const ['s4']),
        ],
      ),
      students: [st('s1', '1'), st('s2', '2'), st('s3', '3'), st('s4', '4'), st('s5', '5')],
      sessions: [
        Session(id: 'ses1', number: 1, date: '2026-12-01', groups: const ['1']),
        Session(id: 'ses2', number: 2, date: '2026-12-02', groups: const ['2']),
        Session(id: 'ses3', number: 3, date: '2026-12-03', groups: const ['4']),
        Session(id: 'sesAll', number: 4, date: '2026-12-04'),
      ],
      attendance: {
        's1': {'ses1': AttStatus.present},
        's4': {'ses3': AttStatus.present},
      },
      grades: {
        's1': const ManualGrades(research: 5),
        's4': const ManualGrades(research: 4),
      },
    );

void main() {
  test('no assignment at all: the roster is empty, not everyone\'s students', () {
    final snap = fixture();
    // His account has no assignment, so his published groups are empty.
    final view = scopedSnapshot(snap, GroupScope.groups(const []));

    expect(view.students, isEmpty);
    expect(view.sessions, isEmpty);
    expect(view.attendance, isEmpty);
    expect(view.grades, isEmpty);
    expect(view.course.researches, isEmpty);
    // The course itself is untouched, so the screen still has its title.
    expect(view.course.name, 'مدخل الى علم المكتبات');
    // And the full snapshot is untouched by the read.
    expect(snap.students.length, 5);
  });

  test('two teachers on one module never see each other\'s students', () {
    final snap = fixture();
    final a = scopedSnapshot(snap, GroupScope.groups(const ['1', '2', '3']));
    final b = scopedSnapshot(snap, GroupScope.groups(const ['4', '5']));

    expect(a.students.map((s) => s.id), ['s1', 's2', 's3']);
    expect(b.students.map((s) => s.id), ['s4', 's5']);
    // Nothing in common.
    expect(a.students.map((s) => s.id).toSet().intersection(b.students.map((s) => s.id).toSet()), isEmpty);
    // Together they are the whole module, so no student falls through.
    expect({...a.students.map((s) => s.id), ...b.students.map((s) => s.id)},
        snap.students.map((s) => s.id).toSet());
  });

  test('two teachers never see each other\'s sessions', () {
    final snap = fixture();
    final a = scopedSnapshot(snap, GroupScope.groups(const ['1', '2', '3']));
    final b = scopedSnapshot(snap, GroupScope.groups(const ['4', '5']));

    expect(a.sessions.map((s) => s.id), containsAll(['ses1', 'ses2']));
    expect(a.sessions.map((s) => s.id), isNot(contains('ses3')));
    expect(b.sessions.map((s) => s.id), contains('ses3'));
    expect(b.sessions.map((s) => s.id), isNot(contains('ses1')));
    // A session recorded for the whole module reads for both.
    expect(a.sessions.map((s) => s.id), contains('sesAll'));
    expect(b.sessions.map((s) => s.id), contains('sesAll'));
  });

  test('marks and research follow the students, not the module', () {
    final snap = fixture();
    final a = scopedSnapshot(snap, GroupScope.groups(const ['1', '2', '3']));
    final b = scopedSnapshot(snap, GroupScope.groups(const ['4', '5']));

    expect(a.grades.keys, ['s1']);
    expect(b.grades.keys, ['s4']);
    expect(a.attendance.keys, ['s1']);
    expect(b.attendance.keys, ['s4']);

    expect(a.course.researches.map((r) => r.id), ['r1']);
    expect(b.course.researches.map((r) => r.id), ['r4']);
    // B cannot reach A's research through the student lookup.
    expect(Calc.researchOfStudent(b, 's1'), isNull);
    expect(Calc.researchOfStudent(b, 's4')?.id, 'r4');
  });

  test('everyone is today\'s behaviour: the same snapshot, untouched', () {
    final snap = fixture();
    final view = scopedSnapshot(snap, GroupScope.everyone);
    expect(identical(view, snap), isTrue);
    expect(view.students.length, 5);
  });
}
