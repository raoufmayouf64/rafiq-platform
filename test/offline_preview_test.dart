import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rafiq_app/screens/shell.dart';

import 'screens_test.dart' show host, shot, loadFonts, seeded;

/// The dashboard as it looks with no signal: the same numbers he left, and one
/// line that says they are the copy kept on the phone.
void main() {
  testWidgets('offline strip preview', (t) async {
    t.view.physicalSize = const Size(1080, 1400);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    await t.runAsync(loadFonts);
    final app = (await t.runAsync(seeded))!;
    app.fromCache = true;
    app.cachedAt = DateTime(2026, 12, 20, 21, 42);
    app.loading = false;
    await t.pumpWidget(host(ChangeNotifierProvider.value(
      value: app,
      child: TeacherShell(initial: 0, email: 'raoufmayouf64@gmail.com', onSignOut: () async {}),
    )));
    await t.pump(const Duration(milliseconds: 700));
    await t.pump(const Duration(milliseconds: 700));
    await shot(t, 'of1_offline');
  });
}
