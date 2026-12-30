import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:rafiq_app/screens/change_password.dart';
import 'package:rafiq_app/screens/manager.dart';

import 'screens_test.dart' show host, shot, loadFonts;

/// The password screen in the three states a person actually meets it, and the
/// manager's queue with the two decisions it exists for. Rendered from the real
/// widgets; the names and numbers in them are sample data.
void main() {
  testWidgets('change password: empty', (t) async {
    t.view.physicalSize = const Size(1080, 2100);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    await t.runAsync(loadFonts);
    await t.pumpWidget(host(ChangePasswordScreen(change: (a, b) async {})));
    await t.pump(const Duration(milliseconds: 300));
    await shot(t, 'pw1_empty');
  });

  testWidgets('change password: refused', (t) async {
    t.view.physicalSize = const Size(1080, 2100);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    await t.runAsync(loadFonts);
    await t.pumpWidget(host(ChangePasswordScreen(change: (a, b) async {
      throw Exception('[firebase_auth/wrong-password] The password is invalid');
    })));
    await t.enterText(find.byType(TextField).at(0), 'secret12');
    await t.enterText(find.byType(TextField).at(1), 'newpass12');
    await t.enterText(find.byType(TextField).at(2), 'newpass12');
    t.widget<FilledButton>(find.byType(FilledButton)).onPressed!.call();
    await t.pump(const Duration(milliseconds: 200));
    await t.pump(const Duration(milliseconds: 400));
    await shot(t, 'pw2_wrong');
  });

  testWidgets('change password: done', (t) async {
    t.view.physicalSize = const Size(1080, 2100);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    await t.runAsync(loadFonts);
    await t.pumpWidget(host(ChangePasswordScreen(change: (a, b) async {})));
    await t.enterText(find.byType(TextField).at(0), 'secret12');
    await t.enterText(find.byType(TextField).at(1), 'newpass12');
    await t.enterText(find.byType(TextField).at(2), 'newpass12');
    t.widget<FilledButton>(find.byType(FilledButton)).onPressed!.call();
    await t.pump(const Duration(milliseconds: 200));
    await t.pump(const Duration(milliseconds: 400));
    await shot(t, 'pw3_done');
  });

  testWidgets('manager queue with two decisions waiting', (t) async {
    t.view.physicalSize = const Size(1080, 2100);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    await t.runAsync(loadFonts);
    await t.pumpWidget(host(ManagerQueueScreen(
      cards: const [
        CardQueueItem(
          uid: 'sample-student-1',
          name: 'أمينة بن يوسف',
          regNo: '262600112233',
          specialty: 'علوم انسانية',
          year: 'ليسانس 1',
          group: 'فوج 3',
        ),
      ],
      teachers: const [
        TeacherQueueItem(
          uid: 'sample-teacher-1',
          name: 'سليم حمداني',
          email: 'salim.hamdani@univ-msila.dz',
          institution: 'جامعة المسيلة',
        ),
      ],
      onApproveCard: (c) {},
      onRejectCard: (c) {},
      onApproveTeacher: (t) {},
      onRejectTeacher: (t) {},
      onRefresh: () async {},
    )));
    await t.pump(const Duration(milliseconds: 300));
    await shot(t, 'mgr1_queue');
  });
}
