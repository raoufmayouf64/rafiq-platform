import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq_app/assignments.dart';

void main() {
  test('the first assignment is written with the groups being claimed', () {
    final seed = assignmentSeed(
      moduleId: 'lib1-2026-a',
      teacherUid: 'uid-1',
      yearKey: 'ليسانس1',
      portalCode: 'lib1-2026-a',
      groups: const ['7'],
    );
    // The rules refuse an assignment with an empty list, and a group lock is
    // only allowed once the assignment exists - an empty seed is why every
    // save came back as «مأخوذ من أستاذ آخر».
    expect(seed['groups'], ['7']);
    expect((seed['groups'] as List).isNotEmpty, isTrue);
    expect(seed['moduleId'], 'lib1-2026-a');
    expect(seed['teacherUid'], 'uid-1');
    expect(seed['yearKey'], 'ليسانس1');
    expect(seed['portalCode'], 'lib1-2026-a');
  });

  test('the seed copies the list instead of aliasing the caller\'s', () {
    final mine = <String>['مجموعة أ'];
    final seed = assignmentSeed(
      moduleId: 'm',
      teacherUid: 'u',
      yearKey: 'y',
      portalCode: 'p',
      groups: mine,
    );
    mine.add('فوج 2');
    expect(seed['groups'], ['مجموعة أ']);
  });
}
