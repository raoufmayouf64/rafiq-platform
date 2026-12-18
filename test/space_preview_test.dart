import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq_app/discussion.dart';
import 'package:rafiq_app/screens/discussion_screens.dart';
import 'screens_test.dart' show host, shot, loadFonts;

/// Frames for the shared discussion thread, teacher side and student side.
void main() {
  testWidgets('space preview', (t) async {
    t.view.physicalSize = const Size(1080, 2000);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    await t.runAsync(loadFonts);
    final space = MemoryDiscussion();
    discussionSource = space;
    await space.send('m1', 'أستاذ، هل البحث يكون فردياً أم في فريق؟', asTeacher: false, uid: 's1', name: 'خولة بن عمر');
    await space.send('m1', 'في هذا المقياس يكون في فريق من اثنين أو ثلاثة، والتسليم واحد لكل فريق.', asTeacher: true, uid: 't1', name: 'الأستاذ');
    await space.send('m1', 'شكراً. وهل يمكن تغيير الموضوع بعد التسجيل؟', asTeacher: false, uid: 's2', name: 'مزيان يوسف');

    await t.pumpWidget(host(SpaceScreen(code: 'm1', title: 'منهجية البحث العلمي', asTeacher: true, source: space, uid: 't1')));
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(milliseconds: 400));
    await shot(t, 'c1_space_teacher');
  });
}
