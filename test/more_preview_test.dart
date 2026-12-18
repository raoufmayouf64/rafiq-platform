import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rafiq_app/discussion.dart';
import 'package:rafiq_app/screens/discussion_screens.dart';
import 'package:rafiq_app/screens/modules.dart';
import 'package:rafiq_app/screens/more.dart';
import 'screens_test.dart' show host, shot, loadFonts, seeded;

void main() {
  testWidgets('modules, settings, space preview', (t) async {
    t.view.physicalSize = const Size(1080, 2200);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    await t.runAsync(loadFonts);
    final app = (await t.runAsync(seeded))!;

    await t.pumpWidget(host(ChangeNotifierProvider.value(value: app, child: const ModulesScreen())));
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(milliseconds: 400));
    await shot(t, 'm1_modules');

    await t.pumpWidget(host(ChangeNotifierProvider.value(value: app, child: const SettingsScreen())));
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(milliseconds: 400));
    await shot(t, 'm2_settings');

    await t.pumpWidget(host(ChangeNotifierProvider.value(value: app, child: const CourseScreen())));
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(milliseconds: 400));
    await shot(t, 'm4_course');

    await t.pumpWidget(host(ChangeNotifierProvider.value(value: app, child: const StudentSettingsScreen())));
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(milliseconds: 400));
    await shot(t, 'm5_student_settings');

    final d = MemoryDiscussion()
      ..seed('k7m2xq4p', [
        DiscussionMsg(from: 't', uid: 't', name: 'الأستاذ', text: 'السلام عليكم، غداً ننهي محور الفهرسة. جهّزوا أسئلتكم.', at: DateTime.now().millisecondsSinceEpoch - 7200000),
        DiscussionMsg(from: 's', uid: 's1', name: 'سارة حداد', text: 'أستاذ، هل الفهرس التحليلي داخل في الامتحان؟', at: DateTime.now().millisecondsSinceEpoch - 5400000),
        DiscussionMsg(from: 't', uid: 't', name: 'الأستاذ', text: 'نعم، مع مثال تطبيقي على بطاقة فهرسة.', at: DateTime.now().millisecondsSinceEpoch - 3600000),
        DiscussionMsg(from: 's', uid: 's2', name: 'أمين بن علي', text: 'شكراً أستاذ.', at: DateTime.now().millisecondsSinceEpoch - 900000),
      ]);
    await t.pumpWidget(host(ChangeNotifierProvider.value(
      value: app,
      child: SpaceScreen(code: 'k7m2xq4p', title: 'مدخل الى علم المكتبات', asTeacher: true, source: d, uid: 't'),
    )));
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(milliseconds: 400));
    await shot(t, 'm3_space');
  });
}
