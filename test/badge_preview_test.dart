import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq_app/auth_service.dart';
import 'package:rafiq_app/models.dart';
import 'package:rafiq_app/screens/portal.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'screens_test.dart' show host, shot, loadFonts;

class _S extends PortalSource {
  @override
  Future<PortalData?> fetch(String code, String regNo) async => null;
  @override
  Future<List<ModuleCard>> cards(Account a) async => [
        ModuleCard(const CatalogEntry(id: '1', module: 'مدخل الى علم المكتبات', specialty: 'علوم انسانية واجتماعية', year: 'ليسانس 1', groups: ['01'], code: 'c1'),
            CardState.approved, matched: true, research: 'أثر الرقمنة على المكتبات الجامعية'),
      ];
}

void main() {
  testWidgets('badge preview', (t) async {
    t.view.physicalSize = const Size(1080, 1500);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({});
    await t.runAsync(loadFonts);
    const a = Account(role: 'student', first: 'عبد رؤوف', last: '', bac: '202335614219', specialty: 'علوم انسانية واجتماعية', year: 'ليسانس 1', group: '01');
    await t.pumpWidget(host(StudentHome(source: _S(), account: a)));
    await t.pump(const Duration(milliseconds: 600));
    await t.pump(const Duration(milliseconds: 600));
    await shot(t, '12_student_badge_new');
  });
}
