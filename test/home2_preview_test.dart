import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rafiq_app/auth_service.dart' show Account;
import 'package:rafiq_app/models.dart' show CatalogEntry;
import 'package:rafiq_app/screens/portal.dart' show StudentHome, PortalSource, ModuleCard, CardState, PortalData;
import 'package:rafiq_app/theme.dart';

final key = GlobalKey();

class FakeSource extends PortalSource {
  @override
  Future<PortalData?> fetch(String code, String regNo) async => null;
  @override
  Future<List<ModuleCard>> cards(Account a) async => [
        ModuleCard(const CatalogEntry(id: 't1', module: 'مدخل إلى علم المكتبات', specialty: 'علوم إنسانية واجتماعية', year: 'ليسانس 1', groups: ['01'], code: 'AB12CD34'), CardState.approved, matched: true, research: 'من الوثيقة إلى المعلمة الرقمية', prof: 'أ. بن عيسى خديجة'),
        ModuleCard(const CatalogEntry(id: 't2', module: 'منهجية البحث العلمي', specialty: 'علوم إنسانية واجتماعية', year: 'ليسانس 1', groups: ['01'], code: 'EF56GH78'), CardState.approved, matched: true, prof: 'أ. بوزيد سمير'),
        ModuleCard(const CatalogEntry(id: 't3', module: 'اتصال وعلاقات عامة', specialty: 'علوم إنسانية واجتماعية', year: 'ماستر 1', groups: ['02'], code: 'IJ90KL12'), CardState.pending, matched: true),
        ModuleCard(const CatalogEntry(id: 't4', module: 'تاريخ الكتاب والمخطوط', specialty: 'علوم إنسانية واجتماعية', year: 'ليسانس 1', groups: ['01'], code: 'MN34OP56'), CardState.none, matched: false),
      ];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final l = FontLoader('Tajawal');
    for (final f in ['Regular', 'Medium', 'Bold']) {
      l.addFont(rootBundle.load('assets/fonts/Tajawal-$f.ttf'));
    }
    await l.load();
    final ic = FontLoader('MaterialIcons')..addFont(File('test/fonts/MaterialIcons-Regular.otf').readAsBytes().then((b) => ByteData.view(b.buffer)));
    await ic.load();
  });
  testWidgets('student home, 2 cards per row', (t) async {
    SharedPreferences.setMockInitialValues({});
    t.view.physicalSize = const Size(786, 1700);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    const acc = Account(role: 'student', first: 'رؤوف', last: 'معيوف', bac: '20230001', specialty: 'علوم إنسانية واجتماعية', year: 'ليسانس 1', group: '01');
    await t.pumpWidget(RepaintBoundary(key: key, child: MaterialApp(
      debugShowCheckedModeBanner: false, theme: buildTheme(), locale: const Locale('ar'),
      home: Directionality(textDirection: TextDirection.rtl, child: StudentHome(source: FakeSource(), account: acc)),
    )));
    await t.pumpAndSettle();
    await t.runAsync(() async {
      final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 1.5);
      final d = await img.toByteData(format: ui.ImageByteFormat.png);
      File('/tmp/shots/home2.png').writeAsBytesSync(d!.buffer.asUint8List());
    });
  });
}
