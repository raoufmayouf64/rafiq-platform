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

    await OfflineCache.save(snap, owner: 'firebase:teacher-a');
    final back = await OfflineCache.load(owner: 'firebase:teacher-a');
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
    expect(await OfflineCache.load(owner: 'firebase:teacher-a'), isNull);
  });

  test('a cold start never shows the snapshot to another account or backend', () async {
    final dir = await Directory.systemTemp.createTemp('rafiq-cache-owner');
    OfflineCache.overrideDir = dir.path;
    addTearDown(() async {
      OfflineCache.overrideDir = null;
      await dir.delete(recursive: true);
    });
    await File('${dir.path}/rafiq_last_snapshot.json').writeAsString(
      '{"at":"2026-12-22T00:00:00Z","course":{"name":"Legacy private data"}}',
    );
    expect(await OfflineCache.load(owner: 'firebase:teacher-a'), isNull);
    await OfflineCache.save(const Snapshot(course: Course(name: 'module A')),
      owner: 'firebase:teacher-a');
    expect(await OfflineCache.load(owner: 'firebase:teacher-b'), isNull);
    expect(await OfflineCache.load(owner: 'supabase:teacher-a'), isNull);
    expect(await OfflineCache.load(owner: ''), isNull);
    await OfflineCache.save(const Snapshot(course: Course(name: 'module B')),
      owner: 'firebase:teacher-b');
    expect((await OfflineCache.load(owner: 'firebase:teacher-a'))?.$1.course.name, 'module A');
    expect((await OfflineCache.load(owner: 'firebase:teacher-b'))?.$1.course.name, 'module B');
  });
}
