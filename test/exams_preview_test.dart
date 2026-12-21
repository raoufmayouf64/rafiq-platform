import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rafiq_app/app_state.dart';
import 'package:rafiq_app/exams.dart';
import 'package:rafiq_app/models.dart';
import 'package:rafiq_app/screens/exams_screen.dart';
import 'package:rafiq_app/store.dart';

import 'screens_test.dart' show host, shot, loadFonts, seeded;

/// What the teacher sees when he opens برمجة الامتحانات: the exams he set, in
/// order, with the nearest first.
void main() {
  testWidgets('exams preview', (t) async {
    t.view.physicalSize = const Size(1080, 2000);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    await t.runAsync(loadFonts);
    final app = (await t.runAsync(seeded))!;

    examsApiOverride = MemoryExams.new;
    addTearDown(() => examsApiOverride = null);
    final api = examsApi();
    final code = app.course.portalCode;
    final now = DateTime.now();
    await api.save(code, Exam(group: 'فوج 1', date: now.add(const Duration(days: 2)), start: '09:00', room: 'قاعة 7'));
    await api.save(code, Exam(group: 'فوج 2', date: now.add(const Duration(days: 5)), start: '13:30', minutes: 120, room: 'مدرج ب'));
    await api.save(code, Exam(group: '', date: now.subtract(const Duration(days: 3)), start: '10:00', room: 'قاعة 3'));

    await t.pumpWidget(host(ChangeNotifierProvider.value(value: app, child: const ExamsScreen())));
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(milliseconds: 400));
    await shot(t, 'ex1_exams');
    expect(find.text('برمجة الامتحانات'), findsOneWidget);
  });

  /// Groups chosen on «أفواج» for a module with no roster yet — his case. The
  /// field must offer them, not «كل الأفواج» alone.
  testWidgets('exam group field reads the groups he chose', (t) async {
    t.view.physicalSize = const Size(1080, 2000);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    await t.runAsync(loadFonts);
    examsApiOverride = MemoryExams.new;
    addTearDown(() => examsApiOverride = null);

    final chosen = AppState(MemoryStore(
      const Snapshot(course: Course(name: 'مقياس جديد')),
      ['فوج 1', 'فوج 2'],
    ));
    await t.runAsync(() async => Future<void>.delayed(const Duration(milliseconds: 20)));
    await t.pumpWidget(host(ChangeNotifierProvider.value(value: chosen, child: const ExamsScreen())));
    await t.pump(const Duration(milliseconds: 400));
    await t.tap(find.text('امتحان جديد').first);
    await t.pump(const Duration(milliseconds: 500));
    await t.pump(const Duration(milliseconds: 200));
    expect(find.text('كل الأفواج'), findsOneWidget);
    await shot(t, 'ex3_chosen_groups');
    await t.tap(find.text('كل الأفواج'));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('فوج 1'), findsWidgets);
    await t.pump(const Duration(milliseconds: 200));
    await shot(t, 'ex3b_group_menu');
  });

  /// A module with no groups anywhere: no «كل» alone, a typed field and one
  /// line saying where groups come from.
  testWidgets('exam group field when there are no groups', (t) async {
    t.view.physicalSize = const Size(1080, 2000);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    await t.runAsync(loadFonts);
    examsApiOverride = MemoryExams.new;
    addTearDown(() => examsApiOverride = null);

    final bare = AppState(MemoryStore(const Snapshot(course: Course(name: 'مقياس جديد'))));
    await t.runAsync(() async => Future<void>.delayed(const Duration(milliseconds: 20)));
    await t.pumpWidget(host(ChangeNotifierProvider.value(value: bare, child: const ExamsScreen())));
    await t.pump(const Duration(milliseconds: 400));
    await t.tap(find.text('امتحان جديد').first);
    await t.pump(const Duration(milliseconds: 500));
    await t.pump(const Duration(milliseconds: 200));
    expect(find.textContaining('لا أفواج في هذا المقياس بعد'), findsOneWidget);
    await shot(t, 'ex4_nogroups');
  });
}
