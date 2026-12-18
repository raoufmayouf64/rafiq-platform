import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rafiq_app/screens/shell.dart';
import 'screens_test.dart' show host, shot, loadFonts, seeded;

/// The restyled dashboard, light mode, with the seeded module's real numbers.
void main() {
  testWidgets('dashboard preview', (t) async {
    t.view.physicalSize = const Size(1080, 3050);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    await t.runAsync(loadFonts);
    final app = (await t.runAsync(seeded))!;
    await t.pumpWidget(host(ChangeNotifierProvider.value(
      value: app,
      child: TeacherShell(initial: 0, email: 'raoufmayouf64@gmail.com', onSignOut: () async {}),
    )));
    await t.pump(const Duration(milliseconds: 700));
    await t.pump(const Duration(milliseconds: 700));
    await shot(t, 'd1_dashboard_light');
  });
}
