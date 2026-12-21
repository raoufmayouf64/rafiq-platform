import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq_app/models.dart';
import 'package:rafiq_app/offline_cache.dart';

/// The copy kept on the phone has to come back exactly as it went in: a
/// teacher with no signal must see his marks, not a blank list.
void main() {
  test('a snapshot survives the round trip', () async {
    final dir = await Directory.systemTemp.createTemp('rafiq-cache');
    OfflineCache.overrideDir = dir.path;
    addTearDown(() async {
      OfflineCache.overrideDir = null;
      await dir.delete(recursive: true);
    });

    const snap = Snapshot(
      course: Course(name: 'منهجية البحث العلمي', semester: 'السداسي الثالث', profName: 'أ. عبد الرزاق غزال'),
      students: [
        Student(id: 's1', regNo: '20241001', firstName: 'أمين', lastName: 'بن عيسى', group: 'فوج 1'),
        Student(id: 's2', regNo: '20241002', firstName: 'سارة', lastName: 'حداد', group: 'فوج 2'),
      ],
      sessions: [Session(id: 'x1', number: 1, date: '2026-12-01')],
      attendance: {
        's1': {'x1': AttStatus.absent},
        's2': {'x1': AttStatus.present},
      },
      grades: {
        's1': ManualGrades(research: 3, exam1: 2.5, exam2: 4, participation: 1),
      },
    );

    await OfflineCache.save(snap);
    final back = await OfflineCache.load();
    expect(back, isNotNull);
    final (s, at) = back!;
    expect(s.course.name, snap.course.name);
    expect(s.course.profName, snap.course.profName);
    expect(s.students.length, 2);
    expect(s.students.first.regNo, '20241001');
    expect(s.students.first.lastName, 'بن عيسى');
    expect(s.attendance['s1']?['x1'], AttStatus.absent);
    expect(s.attendance['s2']?['x1'], AttStatus.present);
    expect(s.grades['s1']?.research, 3);
    expect(s.sessions.single.id, 'x1');
    expect(at.isAfter(DateTime.now().subtract(const Duration(minutes: 1))), isTrue);
  });

  test('an empty cache reads as no cache, not as an empty module', () async {
    final dir = await Directory.systemTemp.createTemp('rafiq-cache-empty');
    OfflineCache.overrideDir = dir.path;
    addTearDown(() async {
      OfflineCache.overrideDir = null;
      await dir.delete(recursive: true);
    });
    expect(await OfflineCache.load(), isNull);
  });

  // The copy on the phone belongs to the account that wrote it: a different
  // account starting a session must not inherit another teacher's module.
  test('a snapshot is dropped only when a different account takes over', () {
    expect(OfflineCache.belongsToAnother('a', 'b'), isTrue);
    expect(OfflineCache.belongsToAnother('a', 'a'), isFalse);
    expect(OfflineCache.belongsToAnother(null, 'a'), isFalse);
    expect(OfflineCache.belongsToAnother('a', null), isFalse);
  });
}
