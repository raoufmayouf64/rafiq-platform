import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq_app/models.dart';
import 'package:rafiq_app/screens/students.dart';

Student _s(String reg, String group) =>
    Student(id: '', regNo: reg, lastName: 'لقب', firstName: 'اسم', group: group);

void main() {
  test('group cards: the same group written three ways is one card', () {
    final buckets = groupBuckets([
      _s('1', 'فوج 1'),
      _s('2', '1'),
      _s('3', 'فوج1'),
      _s('4', 'فوج 2'),
      _s('5', ''),
    ]);
    expect(buckets.length, 3);
    expect(buckets.firstWhere((b) => b.key.isNotEmpty && b.label.contains('1')).count, 3);
    expect(buckets.last.key, '');
    expect(buckets.last.label, 'بلا فوج');
    expect(buckets.fold<int>(0, (n, b) => n + b.count), 5);
  });

  test('group cards: no unassigned card when every student has a group', () {
    final buckets = groupBuckets([_s('1', 'فوج 1'), _s('2', 'فوج 1')]);
    expect(buckets.length, 1);
    expect(buckets.single.count, 2);
    expect(buckets.any((b) => b.key.isEmpty), isFalse);
  });

  test('group cards: an empty roster has no cards', () {
    expect(groupBuckets(const []), isEmpty);
  });
}
