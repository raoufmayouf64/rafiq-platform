import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rafiq_app/change_log.dart';
import 'package:rafiq_app/screens/change_log_screen.dart';
import 'package:rafiq_app/screens/notes_sheet.dart';
import 'package:rafiq_app/student_notes.dart';

import 'screens_test.dart' show host, shot, loadFonts, seeded;

/// The two pieces he asked for last: the note a teacher leaves on a mark, and
/// the module's own history.
void main() {
  testWidgets('notes and change log preview', (t) async {
    t.view.physicalSize = const Size(1080, 1800);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    await t.runAsync(loadFonts);
    final app = (await t.runAsync(seeded))!;

    notesApiOverride = MemoryNotes.new;
    addTearDown(() => notesApiOverride = null);
    final code = app.course.portalCode;
    final st = app.snap.students.first;
    await notesApi().add(code, st.id, 'بحثك جيد، أضف المراجع في الهامش قبل التسليم.', kind: 'mark');
    await notesApi().add(code, st.id, 'غياب غير مبرر في الحصة الثالثة.', kind: 'absence');

    await t.pumpWidget(host(ChangeNotifierProvider.value(
      value: app,
      child: Builder(builder: (c) => Scaffold(
        body: NotesSheet(student: st, portalCode: code),
      )),
    )));
    await t.pump(const Duration(milliseconds: 400));
    await shot(t, 'nt1_notes');

    MemoryLog.add('علامات بن عيسى أمين: بحوث 3.00 · امتحان 1 2.50 · امتحان 2 4.00 · مشاركة 1.00',
        table: 'grades', action: 'update');
    // The sample says what the trigger now writes: the Arabic word, never the
    // database's own «absent».
    MemoryLog.add('حضور حداد سارة: غائب', table: 'attendance', action: 'insert');
    MemoryLog.add('برمجة امتحان 2026-12-22 09:00 — قاعة 7', table: 'exams', action: 'insert');
    MemoryLog.add('إضافة الطالب مزيان يوسف — فوج 1', table: 'students', action: 'insert');
    changeLogApiOverride = MemoryLog.new;
    addTearDown(() => changeLogApiOverride = null);

    await t.pumpWidget(host(ChangeNotifierProvider.value(
      value: app,
      child: const ChangeLogScreen(),
    )));
    await t.pump(const Duration(milliseconds: 400));
    await shot(t, 'cl1_changelog');
    expect(find.text('سجل التغييرات'), findsOneWidget);
  });
}
