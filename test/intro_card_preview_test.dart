import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rafiq_app/screens/more.dart';
import 'screens_test.dart' show host, shot, loadFonts, seeded;

/// Frames for the professor intro: what the teacher edits and what the
/// student reads back.
void main() {
  testWidgets('professor intro preview', (t) async {
    t.view.physicalSize = const Size(1080, 2100);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    await t.runAsync(loadFonts);

    final app = (await t.runAsync(seeded))!;
    await t.runAsync(() => app.store.saveCourse(app.course.copyWith(
          profName: 'د. عبد الرزاق غزال',
          profTitle: 'أستاذ محاضر - قسم علوم التربية',
          profBio: 'أستاذ المنهجية ومناهج البحث في العلوم الاجتماعية، مهتم بتقويم الأعمال الموجهة وتكوين الطلبة على الكتابة الأكاديمية.',
        )));

    await t.pumpWidget(host(ChangeNotifierProvider.value(value: app, child: const CourseScreen())));
    await t.pump(const Duration(milliseconds: 300));
    await shot(t, 'p2_intro_card');

    await t.pumpWidget(host(ChangeNotifierProvider.value(value: app, child: const CourseEditor())));
    await t.pump(const Duration(milliseconds: 300));
    await shot(t, 'p3_intro_edit');
  });
}
