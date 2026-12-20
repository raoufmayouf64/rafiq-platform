import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq_app/auth_service.dart';
import 'package:rafiq_app/models.dart';
import 'package:rafiq_app/screens/login.dart';
import 'screens_test.dart' show host, shot, loadFonts;

/// Frames for the way in: login, and the sign-up form for a student.
void main() {
  testWidgets('auth preview', (t) async {
    t.view.physicalSize = const Size(1080, 2200);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    await t.runAsync(loadFonts);
    final svc = FirebaseAuthService(listsLoader: () async => const CatalogLists());

    await t.pumpWidget(host(AuthScreen(service: svc)));
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(milliseconds: 400));
    await shot(t, 'a1_login');

    await t.tap(find.text('إنشاء حساب جديد'));
    await t.pump(const Duration(milliseconds: 300));
    await t.pump(const Duration(milliseconds: 300));
    await shot(t, 'a2_signup_teacher');

    await t.tap(find.text('طالب'));
    await t.pump(const Duration(milliseconds: 300));
    await t.pump(const Duration(milliseconds: 300));
    await shot(t, 'a3_signup_student');
  });
}
