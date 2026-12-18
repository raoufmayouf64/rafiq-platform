import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rafiq_app/screens/shell.dart';
import 'screens_test.dart' show host, shot, loadFonts, seeded;

void main() {
  testWidgets('attendance preview', (t) async {
    t.view.physicalSize = const Size(1080, 2200);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    await t.runAsync(loadFonts);
    final app = (await t.runAsync(seeded))!;
    await t.pumpWidget(host(ChangeNotifierProvider.value(
      value: app,
      child: TeacherShell(initial: 2, email: 'raoufmayouf64@gmail.com', onSignOut: () async {}),
    )));
    await t.pump(const Duration(milliseconds: 500));
    await t.pump(const Duration(milliseconds: 500));
    await shot(t, 'd6_attendance');
  });
}
