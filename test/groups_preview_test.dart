import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq_app/assignments.dart';
import 'package:rafiq_app/screens/groups_screen.dart';
import 'package:rafiq_app/design_system.dart';
import 'package:rafiq_app/screens/group_picker.dart';
import 'package:rafiq_app/screens/shell.dart';
import 'package:rafiq_app/theme.dart' show darkMode, rebuildAll;
import 'screens_test.dart' show host, shot, loadFonts, seeded;

/// Frames for the أفواج destination: the screen itself, and the drawer with its
/// new entry. Proof that the card is the one he already approved, not a new one.
void main() {
  testWidgets('groups preview', (t) async {
    t.view.physicalSize = const Size(1080, 2200);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    await t.runAsync(loadFonts);

    await t.pumpWidget(host(GroupsScreen(
      moduleName: 'مدخل الى علم المكتبات',
      options: const ['01', '02', '03', '04', '05'],
      initial: const [],
      loadTaken: () async => const [],
      save: (g) async => GroupClaim(mine: g),
    )));
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(milliseconds: 400));
    await shot(t, 'g1_groups_screen');

    // Two names he types himself, in the order he types them: nothing is
    // suggested, so the row holds exactly what he named.
    for (final name in ['مجموعة أ', '7']) {
      await t.enterText(find.byType(TextField), name);
      await t.testTextInput.receiveAction(TextInputAction.done);
      await t.pump(const Duration(milliseconds: 150));
    }
    await shot(t, 'g1b_groups_typed');

    // The save, so the frame carries the snackbar of the same language.
    await t.tap(find.text('حفظ الأفواج'));
    await t.pump(const Duration(milliseconds: 60));
    await t.pump(const Duration(milliseconds: 400));
    await shot(t, 'g4_groups_saved');

    // The same card in dark mode.
    darkMode.value = true;
    await t.pumpWidget(host(GroupsScreen(
      moduleName: 'مدخل الى علم المكتبات',
      options: const ['01', '02', '03', '04', '05'],
      initial: const ['مجموعة أ', '7'],
      loadTaken: () async => const [TakenGroup('4', 'أ. حمادي')],
      save: (g) async => GroupClaim(mine: g),
    )));
    await t.pump(const Duration(milliseconds: 300));
    await t.pump(const Duration(milliseconds: 300));
    await shot(t, 'g5_groups_dark');
    darkMode.value = false;
    rebuildAll();
    await t.pump(const Duration(milliseconds: 200));

    // The same picker where الإعدادات ← نشر المقياس shows it: compact, inside
    // the publish card, with his own group names leading.
    await t.pumpWidget(host(Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: DsCard(
          child: GroupPicker(
            compact: true,
            options: const ['1', '2', '3'],
            initial: const ['مجموعة أ'],
            loadTaken: () async => const [TakenGroup('4', 'أ. حمادي')],
            save: (g) async => GroupClaim(mine: g),
          ),
        ),
      ),
    )));
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(milliseconds: 400));
    await shot(t, 'g7_publish_picker');

    await t.pumpWidget(const SizedBox());
    final app = (await t.runAsync(seeded))!;
    final sk = GlobalKey<ScaffoldState>();
    await t.pumpWidget(host(ChangeNotifierProvider.value(value: app, child: Scaffold(
      key: sk,
      drawer: TeacherDrawer(
        email: 'raoufmayouf64@gmail.com',
        current: 1,
        onSelectTab: (_) {},
      ),
      body: const SizedBox(),
    ))));
    await t.pump(const Duration(milliseconds: 200));
    sk.currentState!.openDrawer();
    await t.pump(const Duration(milliseconds: 500));
    await t.pump(const Duration(milliseconds: 500));
    await shot(t, 'g2_drawer_groups');
  });
}
