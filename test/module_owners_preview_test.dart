import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq_app/module_owners.dart';
import 'package:rafiq_app/screens/module_owners_screen.dart';

import 'screens_test.dart' show host, shot, loadFonts;

/// Who teaches what, as the manager sees it: every module with its teacher,
/// «بلا أستاذ» where there is none, and the teachers with no module at all.
void main() {
  testWidgets('module owners preview', (t) async {
    t.view.physicalSize = const Size(1080, 1700);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    await t.runAsync(loadFonts);
    ownersApiOverride = MemoryOwners.new;
    addTearDown(() => ownersApiOverride = null);

    await t.pumpWidget(host(const ModuleOwnersScreen()));
    await t.pump(const Duration(milliseconds: 400));
    await shot(t, 'mo1_owners');
    expect(find.text('أستاذ كل مقياس'), findsOneWidget);
    expect(find.text('بلا أستاذ'), findsNWidgets(2));
  });
}
