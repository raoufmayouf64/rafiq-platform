import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq_app/module_owners.dart';
import 'package:rafiq_app/screens/module_owners_screen.dart';

import 'screens_test.dart' show host, shot, loadFonts;

/// The two moments of the flow as 79 behaves: the picker, then the
/// confirmation over the list. Both are drawn from the real widget.
void main() {
  testWidgets('module pick preview', (t) async {
    t.view.physicalSize = const Size(1080, 1700);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    await t.runAsync(loadFonts);
    ownersApiOverride = MemoryOwners.new;
    addTearDown(() => ownersApiOverride = null);

    await t.pumpWidget(host(const ModuleOwnersScreen()));
    await t.pump(const Duration(milliseconds: 400));

    // Tap the module with no teacher: the picker opens.
    await t.tap(find.text('منهجية البحث العلمي'));
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(milliseconds: 200));
    await shot(t, 'mo2_picker');

    // Pick a teacher: the confirmation appears.
    await t.tap(find.text('مايوف رؤوف').last);
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(milliseconds: 200));
    await shot(t, 'mo3_confirm');
    expect(find.text('ربط'), findsOneWidget);
  });
}
