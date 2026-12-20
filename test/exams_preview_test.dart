import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rafiq_app/exams.dart';
import 'package:rafiq_app/screens/exams_screen.dart';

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
}
