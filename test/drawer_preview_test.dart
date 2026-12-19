import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq_app/auth_service.dart';
import 'package:rafiq_app/models.dart';
import 'package:rafiq_app/screens/portal.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:provider/provider.dart';
import 'package:rafiq_app/screens/shell.dart';
import 'package:rafiq_app/theme.dart' show darkMode, rebuildAll;
import 'screens_test.dart' show host, shot, loadFonts, seeded;

class _S extends PortalSource {
  PortalData? d;
  @override
  Future<PortalData?> fetch(String code, String regNo) async => d;
  @override
  Future<List<ModuleCard>> cards(Account a) async => [
        ModuleCard(
            const CatalogEntry(
                id: '1', module: 'مدخل الى علم المكتبات', specialty: 'علوم انسانية واجتماعية', year: 'ليسانس 1', groups: ['01'], code: 'c1'),
            CardState.approved,
            matched: true,
            prof: 'أستاذ محاضر محمد بن علي'),
      ];
}

void main() {
  testWidgets('teacher drawer preview, whole drawer', (t) async {
    t.view.physicalSize = const Size(1080, 3200);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    await t.runAsync(loadFonts);
    final app = (await t.runAsync(seeded))!;
    await t.runAsync(() => app.store.saveCourse(app.course.copyWith(profName: 'عبد الرزاق غزال', profTitle: 'أستاذ محاضر')));
    await t.pumpWidget(host(ChangeNotifierProvider.value(
      value: app,
      child: TeacherShell(initial: 2, email: 'abderrazzek.ghezal@univ-msila.dz', onSignOut: () async {}),
    )));
    await t.pump(const Duration(milliseconds: 500));
    await t.tap(find.byIcon(Icons.menu).first);
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(milliseconds: 400));
    // Let the logo decode before the frame, or it captures blank.
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 120)));
    await t.pump(const Duration(milliseconds: 60));
    await shot(t, 'g3_drawer_full');

    // Dark mode, same drawer, with الحضور still the selected row.
    darkMode.value = true;
    rebuildAll();
    await t.pumpWidget(host(ChangeNotifierProvider.value(
      value: app,
      child: TeacherShell(initial: 2, email: 'abderrazzek.ghezal@univ-msila.dz', onSignOut: () async {}),
    )));
    await t.pump(const Duration(milliseconds: 500));
    await t.tap(find.byIcon(Icons.menu).first);
    await t.pump(const Duration(milliseconds: 500));
    await t.pump(const Duration(milliseconds: 400));
    await shot(t, 'g6_drawer_dark');
    darkMode.value = false;
    rebuildAll();
  });

  testWidgets('student drawer preview', (t) async {
    t.view.physicalSize = const Size(1080, 2200);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({});
    await t.runAsync(loadFonts);
    const a = Account(
        role: 'student', first: 'عبد رؤوف', last: '', bac: '202335614219',
        specialty: 'علوم انسانية واجتماعية', year: 'ليسانس 1', group: '01');
    await t.pumpWidget(host(StudentHome(source: _S(), account: a, onSignOut: () async {})));
    await t.pump(const Duration(milliseconds: 600));
    await t.tap(find.byKey(const ValueKey('student-menu')));
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(milliseconds: 400));
    await shot(t, 's1_student_drawer');
  });
}
