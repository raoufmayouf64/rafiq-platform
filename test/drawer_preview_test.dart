import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq_app/auth_service.dart';
import 'package:rafiq_app/models.dart';
import 'package:rafiq_app/screens/portal.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'screens_test.dart' show host, shot, loadFonts;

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
