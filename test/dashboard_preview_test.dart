import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rafiq_app/screens/shell.dart';
import 'package:rafiq_app/theme.dart' show darkMode, rebuildAll;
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

    // The same dashboard in dark mode, through the app's own switch.
    darkMode.value = true;
    // The app rebuilds its MaterialApp on the switch, so the theme itself is
    // rebuilt; the frame must do the same.
    await t.pumpWidget(host(ChangeNotifierProvider.value(
      value: app,
      child: TeacherShell(initial: 0, email: 'raoufmayouf64@gmail.com', onSignOut: () async {}),
    )));
    // The theme comes from the rebuilt MaterialApp; the colours the app reads
    // from its own switch need the rebuild the app does on every change.
    rebuildAll();
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(milliseconds: 400));
    await shot(t, 'd7_dashboard_dark');
    darkMode.value = false;
    rebuildAll();
    await t.pump(const Duration(milliseconds: 200));
  });
}
