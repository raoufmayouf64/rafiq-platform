import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rafiq_app/auth_service.dart';
import 'package:rafiq_app/models.dart';
import 'package:rafiq_app/screens/login.dart';
import 'package:rafiq_app/structure.dart';

import 'screens_test.dart' show host, shot, loadFonts;

UniStructure _tree() => const UniStructure(faculties: [
      FacNode(id: 'fac-8', name: 'كلية العلوم الإنسانية و الإجتماعية', departments: [
        DepNode(id: 'dep-8-6', name: 'قسم علوم الإعلام و الإتصال', specialties: [
          SpecNode(id: 'sp-8-6-l1', name: 'جذع مشترك علوم إنسانية', cycle: 'ليسانس', year: 'ليسانس 1'),
          SpecNode(id: 'sp-8-6-lib-l2', name: 'علم المكتبات', cycle: 'ليسانس', year: 'ليسانس 2'),
        ]),
      ]),
    ]);

void main() {
  testWidgets('signup preview', (t) async {
    t.view.physicalSize = const Size(1080, 2500);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    await t.runAsync(loadFonts);
    StructureSource.setCache(_tree());
    await t.pumpWidget(host(AuthScreen(service: FirebaseAuthService(catalogLoader: () async => const [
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
    await t.enterText(f.at(4), 'password1');
    await t.pump();
    await t.ensureVisible(find.text('اختر الكلية'));
    await t.pumpAndSettle();
    await t.tap(find.text('اختر الكلية'));
    await t.pumpAndSettle();
    await t.tap(find.text('كلية العلوم الإنسانية و الإجتماعية').last);
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('اختر القسم أو الجذع'));
    await t.pumpAndSettle();
    await t.tap(find.text('اختر القسم أو الجذع'));
    await t.pumpAndSettle();
    await t.tap(find.text('قسم علوم الإعلام و الإتصال').last);
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('اختر السنة'));
    await t.pumpAndSettle();
    await t.tap(find.text('اختر السنة'));
    await t.pumpAndSettle();
    await t.tap(find.text('ليسانس 2').last);
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('اختر التخصص'));
    await t.pumpAndSettle();
    await t.tap(find.text('اختر التخصص'));
    await t.pumpAndSettle();
    await t.tap(find.text('علم المكتبات').last);
    await t.pumpAndSettle();
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    await t.pump(const Duration(milliseconds: 600));
    await shot(t, '11_signup_clean');
  });
}
