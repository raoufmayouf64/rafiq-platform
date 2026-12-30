import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:rafiq_app/inapp_reset.dart';

import 'screens_test.dart' show host, shot, loadFonts;

/// The reset screen as a person meets it from the email link: the code checked
/// and the two fields ready, a code the server refuses, and a password set.
/// The address shown is sample data.
void main() {
  Future<void> frame(WidgetTester t, Widget child) async {
    t.view.physicalSize = const Size(1080, 2100);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    await t.runAsync(loadFonts);
    await t.pumpWidget(host(child));
    await t.pump(const Duration(milliseconds: 300));
    await t.pump(const Duration(milliseconds: 300));
  }

  testWidgets('reset: code checked, ready', (t) async {
    await frame(
      t,
      ResetPasswordScreen(
        oobCode: 'SAMPLE-CODE',
        verify: (c) async => 'amina.benyoussef@univ-msila.dz',
        confirm: (c, p) async {},
      ),
    );
    await shot(t, 'rs1_ready');
  });

  testWidgets('reset: expired code', (t) async {
    await frame(
      t,
      ResetPasswordScreen(
        oobCode: 'SAMPLE-CODE',
        verify: (c) async => throw Exception('[firebase_auth/expired-action-code] The action code has expired.'),
        confirm: (c, p) async {},
      ),
    );
    await shot(t, 'rs2_expired');
  });

  testWidgets('reset: password set', (t) async {
    await frame(
      t,
      ResetPasswordScreen(
        oobCode: 'SAMPLE-CODE',
        verify: (c) async => 'amina.benyoussef@univ-msila.dz',
        confirm: (c, p) async {},
      ),
    );
    await t.enterText(find.byType(TextField).at(0), 'newpass12');
    await t.enterText(find.byType(TextField).at(1), 'newpass12');
    t.widget<FilledButton>(find.byType(FilledButton)).onPressed!.call();
    await t.pump(const Duration(milliseconds: 200));
    await t.pump(const Duration(milliseconds: 400));
    await shot(t, 'rs3_done');
  });
}
