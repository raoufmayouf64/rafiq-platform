import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rafiq_app/auth_service.dart';
import 'package:rafiq_app/models.dart';
import 'package:rafiq_app/screens/login.dart';
import 'screens_test.dart' show host, shot, loadFonts;

void main() {
  testWidgets('signup preview', (t) async {
    t.view.physicalSize = const Size(1080, 2500);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    await t.runAsync(loadFonts);
    await t.pumpWidget(host(AuthScreen(service: AuthService(catalogLoader: () async => const [
      CatalogEntry(id: 'tA', module: 'مدخل الى علم المكتبات', specialty: 'علوم انسانية واجتماعية', year: 'ليسانس 1', groups: ['فوج 1', 'فوج 2', 'فوج 3'], code: 'c1'),
    ]))));
    await t.tap(find.text('إنشاء حساب جديد'));
    await t.pump();
    await t.tap(find.text('طالب'));
    await t.pump();
    await t.runAsync(() => Future.delayed(const Duration(milliseconds: 50)));
    await t.pump();
    final f = find.byType(TextField);
    await t.enterText(f.at(0), '20241234');
    await t.enterText(f.at(1), 'أمين');
    await t.enterText(f.at(2), 'بن علي');
    await t.enterText(f.at(3), 'amine@gmail.com');
    await t.enterText(f.at(4), 'علوم انسانية واجتماعية');
    await t.enterText(f.at(5), 'فوج 7');
    await t.enterText(f.at(6), 'سنة أولى ماستر');
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    await t.pump(const Duration(milliseconds: 600));
    await shot(t, '11_signup_clean');
  });
}
