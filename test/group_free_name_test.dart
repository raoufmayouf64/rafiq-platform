import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rafiq_app/assignments.dart';
import 'package:rafiq_app/models.dart';
import 'package:rafiq_app/screens/group_picker.dart';
import 'package:rafiq_app/screens/students.dart';
import 'screens_test.dart' show host, loadFonts;

/// The teacher names his groups himself. A bare number keeps the word he says
/// in class; a name he types is shown and saved exactly as he wrote it, and
/// nothing downstream (students, sessions) depends on it being a number.
void main() {
  test('a typed group name is shown as typed, a bare number as «فوج n»', () {
    expect(groupDisplayLabel('1'), 'فوج 1');
    expect(groupDisplayLabel('01'), 'فوج 01');
    expect(groupDisplayLabel('مجموعة أ'), 'مجموعة أ');
    expect(groupDisplayLabel('فوج النخبة'), 'فوج النخبة');
    expect(groupDisplayLabel('G1'), 'G1');
    expect(groupDisplayLabel('  '), 'بلا فوج');
  });

  test('a named group still groups students and matches its session', () {
    const students = [
      Student(id: 'a', regNo: '1', lastName: 'ب', firstName: 'أ', group: 'مجموعة أ'),
      Student(id: 'b', regNo: '2', lastName: 'د', firstName: 'ج', group: 'مجموعة ب'),
      Student(id: 'c', regNo: '3', lastName: 'و', firstName: 'ح', group: 'مجموعة أ'),
    ];
    final buckets = groupBuckets(students);
    expect(buckets.length, 2);
    final a = buckets.firstWhere((b) => b.label == 'مجموعة أ');
    expect(a.count, 2);
    expect(groupKeyOf(students[2]), a.key);
    // A session created for that group's label belongs to the same key, so the
    // roster of the session is that group and only that group.
    final s = Session(id: 's', number: 1, date: '2026-12-18', groups: const ['مجموعة أ']);
    expect(s.inGroup(a.key), isTrue);
    expect(s.inGroup(buckets.firstWhere((b) => b.label == 'مجموعة ب').key), isFalse);
  });

  testWidgets('typing a group name in the picker saves that exact string', (t) async {
    t.view.physicalSize = const Size(1080, 2200);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    await t.runAsync(loadFonts);

    List<String>? saved;
    await t.pumpWidget(host(Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: GroupPicker(
          options: const ['1', '2', '3'],
          initial: const ['1'],
          loadTaken: () async => const [],
          save: (g) async {
            saved = g;
            return GroupClaim(mine: g);
          },
        ),
      ),
    )));
    await t.pump(const Duration(milliseconds: 300));

    await t.enterText(find.byType(TextField), 'مجموعة أ');
    await t.testTextInput.receiveAction(TextInputAction.done);
    await t.pump(const Duration(milliseconds: 200));

    expect(find.text('مجموعة أ'), findsOneWidget);
    expect(find.text('الفوج مجموعة أ'), findsNothing);

    await t.tap(find.text('حفظ الأفواج'));
    await t.pump(const Duration(milliseconds: 200));
    expect(saved, ['1', 'مجموعة أ']);
  });
}
