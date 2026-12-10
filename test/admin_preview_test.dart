import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rafiq_app/admin_store.dart';
import 'package:rafiq_app/auth_service.dart';
import 'package:rafiq_app/screens/admin.dart';
import 'package:rafiq_app/theme.dart';

final key = GlobalKey();

MemoryAdminStore fixture() {
  final s = MemoryAdminStore(uid: 'admin1');
  s.rows.addAll([
    const AccountRow(uid: 't1', role: 'teacher', name: 'رؤوف معيوف', email: 'r.maayouf@univ-msila.dz', approved: true),
    const AccountRow(uid: 't2', role: 'teacher', name: 'سامي بوزيد', email: 's.bouzid@univ-msila.dz'),
    const AccountRow(uid: 't3', role: 'teacher', name: 'أمينة قاسمي', email: 'a.kasmi@univ-msila.dz'),
    const AccountRow(uid: 't4', role: 'teacher', name: 'كريم حمداني', email: 'k.hamdani@univ-msila.dz', approved: true, suspended: true),
    for (var i = 0; i < 128; i++)
      AccountRow(uid: 'st$i', role: 'student', name: 'طالب $i', email: 'st$i@etu.dz'),
  ]);
  s.published.addAll(const [
    ModuleRow(module: 'منهجية البحث العلمي', specialty: 'علوم إنسانية واجتماعية', year: 'ليسانس 2', ownerUid: 't1', groups: ['فوج 1', 'فوج 2']),
    ModuleRow(module: 'علم النفس التربوي', specialty: 'علوم إنسانية واجتماعية', year: 'ليسانس 3', ownerUid: 't1', groups: ['فوج 1']),
    ModuleRow(module: 'تاريخ الجزائر', specialty: 'تاريخ', year: 'ليسانس 1', ownerUid: 't2', groups: ['فوج 3']),
    ModuleRow(module: 'مناهج البحث', specialty: 'علم المكتبات', year: 'ماستر 1', ownerUid: 't3', groups: ['فوج 4']),
    ModuleRow(module: 'تحليل المحتوى', specialty: 'علم المكتبات', year: 'ماستر 2', ownerUid: 't3', groups: ['فوج 5']),
    ModuleRow(module: 'الإعلام الرقمي', specialty: 'علوم إعلامية', year: 'ليسانس 2', ownerUid: 't4', groups: ['فوج 6']),
    ModuleRow(module: 'تحرير الخبر', specialty: 'علوم إعلامية', year: 'ليسانس 3', ownerUid: 't4', groups: ['فوج 7']),
  ]);
  s.catalog = const PlatformCatalog(
    specialties: ['علوم إنسانية واجتماعية', 'تاريخ', 'علم المكتبات', 'علوم إعلامية'],
    years: ['ليسانس 1', 'ليسانس 2', 'ليسانس 3', 'ماستر 1', 'ماستر 2'],
    groups: ['فوج 1', 'فوج 2', 'فوج 3', 'فوج 4'],
  );
  s.sent.add(Notice(id: 'n1', title: 'صيانة يوم الجمعة', text: 'المنصة متوقفة من 8 حتى 10 صباحا.', at: DateTime.now()));
  return s;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final l = FontLoader('Tajawal');
    for (final f in ['Regular', 'Medium', 'Bold']) {
      l.addFont(rootBundle.load('assets/fonts/Tajawal-$f.ttf'));
    }
    await l.load();
    final ic = FontLoader('MaterialIcons')
      ..addFont(File('test/fonts/MaterialIcons-Regular.otf').readAsBytes().then((b) => ByteData.view(b.buffer)));
    await ic.load();
  });

  final shots = <List<dynamic>>[
    ['a1_home', null],
    ['a2_teachers', 'الأساتذة'],
    ['a3_catalog', 'الكتالوج'],
    ['a4_notices', 'الإعلانات'],
  ];
  for (final m in shots) {
    testWidgets('${m[0]}', (t) async {
      t.view.physicalSize = const Size(780, 2020);
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
      await t.pumpWidget(RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildTheme(),
          locale: const Locale('ar'),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: AdminShell(
              store: fixture(),
              service: AuthService(),
              account: const Account(role: 'admin', first: 'رؤوف', last: 'معيوف'),
            ),
          ),
        ),
      ));
      await t.pumpAndSettle();
      if (m[1] != null) {
        await t.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text(m[1] as String)));
        await t.pumpAndSettle();
      }
      await t.runAsync(() async {
        final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final img = await b.toImage(pixelRatio: 1.2);
        final d = await img.toByteData(format: ui.ImageByteFormat.png);
        Directory('/tmp/shots').createSync(recursive: true);
        File('/tmp/shots/${m[0]}.png').writeAsBytesSync(d!.buffer.asUint8List());
      });
    });
  }
}
