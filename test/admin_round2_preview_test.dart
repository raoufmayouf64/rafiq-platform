import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rafiq_app/admin_store.dart';
import 'package:rafiq_app/auth_service.dart';
import 'package:rafiq_app/screens/admin.dart';
import 'package:rafiq_app/screens/admin_account.dart';
import 'package:rafiq_app/screens/admin_more.dart';
import 'package:rafiq_app/theme.dart';

/// Renders the manager app's new screens (students, account, quick actions,
/// the teacher sheet) so their layout can be looked at. Fixture data only.
final key = GlobalKey();

MemoryAdminStore fixture() {
  final s = MemoryAdminStore(uid: 'admin1');
  s.rows.addAll([
    const AccountRow(uid: 'admin1', role: 'admin', name: 'رؤوف معيوف', email: 'r.maayouf@univ-msila.dz', approved: true),
    const AccountRow(uid: 't2', role: 'teacher', name: 'سامي بوزيد', email: 's.bouzid@univ-msila.dz'),
    const AccountRow(uid: 't3', role: 'teacher', name: 'أمينة قاسمي', email: 'a.kasmi@univ-msila.dz', approved: true),
    const AccountRow(uid: 't4', role: 'teacher', name: 'كريم حمداني', email: 'k.hamdani@univ-msila.dz', approved: true, suspended: true),
    const AccountRow(uid: 'st1', role: 'student', name: 'أمين بوقرة', email: 'a.bougherra@etu.dz', bac: '2023110450', specialty: 'علوم إنسانية واجتماعية', year: 'ليسانس 2', group: 'فوج 1', verified: true),
    const AccountRow(uid: 'st2', role: 'student', name: 'ياسمين بن عيسى', email: 'y.benaissa@etu.dz', bac: '2023110471', specialty: 'علوم إنسانية واجتماعية', year: 'ليسانس 2', group: 'فوج 1', verified: true),
    const AccountRow(uid: 'st3', role: 'student', name: 'محمد زروقي', email: 'm.zerrouki@etu.dz', bac: '2023110488', specialty: 'علوم إنسانية واجتماعية', year: 'ليسانس 2', group: 'فوج 2'),
    const AccountRow(uid: 'st4', role: 'student', name: 'سارة حمدي', email: 's.hamdi@etu.dz', bac: '2023110502', specialty: 'تاريخ', year: 'ليسانس 1', group: 'فوج 3', verified: true),
    const AccountRow(uid: 'st5', role: 'student', name: 'إلياس مزيان', email: 'i.meziane@etu.dz', bac: '2023110519', specialty: 'علم المكتبات', year: 'ماستر 1', group: 'فوج 4', verified: true, suspended: true),
  ]);
  s.published.addAll(const [
    ModuleRow(module: 'منهجية البحث العلمي', specialty: 'علوم إنسانية واجتماعية', year: 'ليسانس 2', ownerUid: 'admin1', groups: ['فوج 1', 'فوج 2']),
    ModuleRow(module: 'علم النفس التربوي', specialty: 'علوم إنسانية واجتماعية', year: 'ليسانس 3', ownerUid: 'admin1', groups: ['فوج 1']),
    ModuleRow(module: 'تاريخ الجزائر', specialty: 'تاريخ', year: 'ليسانس 1', ownerUid: 't3', groups: ['فوج 3']),
  ]);
  s.catalog = const PlatformCatalog(
    specialties: ['علوم إنسانية واجتماعية', 'تاريخ', 'علم المكتبات', 'علوم إعلامية'],
    years: ['ليسانس 1', 'ليسانس 2', 'ليسانس 3', 'ماستر 1', 'ماستر 2'],
    groups: ['فوج 1', 'فوج 2', 'فوج 3', 'فوج 4'],
  );
  s.sent.add(Notice(id: 'n1', title: 'صيانة يوم الجمعة', text: 'المنصة متوقفة من 8 حتى 10 صباحا.', at: DateTime.now()));
  s.reportRows['code1'] = const ModuleReport(
    code: 'code1',
    module: 'منهجية البحث العلمي',
    specialty: 'علوم إنسانية واجتماعية',
    year: 'ليسانس 2',
    students: 34,
    average: 15.05,
    attendance: 0.85,
  );
  s.reportRows['code2'] = const ModuleReport(
    code: 'code2',
    module: 'علم النفس التربوي',
    specialty: 'علوم إنسانية واجتماعية',
    year: 'ليسانس 3',
    students: 21,
    average: 13.4,
    attendance: 0.78,
  );
  s.reportRows['code3'] = const ModuleReport(
    code: 'code3',
    module: 'تاريخ الجزائر',
    specialty: 'تاريخ',
    year: 'ليسانس 1',
    students: 0,
  );
  s.log.addAll([
    ActivityRow(by: 'admin1', action: 'approve', target: 'سامي بوزيد', at: DateTime.now()),
    ActivityRow(by: 'admin1', action: 'suspend', target: 'كريم حمداني', detail: 'تجاوز في الرصد', at: DateTime.now().subtract(const Duration(hours: 3))),
    ActivityRow(by: 'admin1', action: 'settings', detail: 'التسجيل مغلق', at: DateTime.now().subtract(const Duration(days: 1))),
  ]);
  s.settings = const AdminSettings(registrationOpen: false, year: '2026/2027');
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

  Future<void> shoot(WidgetTester t, String name, Widget screen, {bool then = false, String? tapText}) async {
    t.view.physicalSize = const Size(1170, 2532);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        locale: const Locale('ar'),
        home: Directionality(textDirection: TextDirection.rtl, child: screen),
      ),
    ));
    await t.pumpAndSettle();
    await t.runAsync(() async {
      await precacheImage(const AssetImage('assets/logo.png'), t.element(find.byType(MaterialApp)));
    });
    await t.pumpAndSettle();
    if (tapText != null) {
      await t.tap(find.text(tapText).first);
      await t.pumpAndSettle();
    }
    await t.runAsync(() async {
      final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 3);
      final d = await img.toByteData(format: ui.ImageByteFormat.png);
      Directory('/downloads/adminapp').createSync(recursive: true);
      File('/downloads/adminapp/$name.png').writeAsBytesSync(d!.buffer.asUint8List());
    });
    if (then) {
      await t.pumpAndSettle();
    }
  }

  const account = Account(role: 'admin', first: 'رؤوف', last: 'معيوف');

  testWidgets('home_v2', (t) async {
    await shoot(t, 'home_v2', AdminShell(store: fixture(), service: AuthService(), account: account));
  });

  testWidgets('teachers_v2', (t) async {
    await shoot(t, 'teachers_v2', AdminShell(store: fixture(), service: AuthService(), account: account), tapText: 'الأساتذة');
  });

  testWidgets('teacher_sheet', (t) async {
    await shoot(t, 'teacher_sheet', AdminShell(store: fixture(), service: AuthService(), account: account),
        tapText: 'الأساتذة');
    await t.tap(find.text('عرض الملف').first);
    await t.pumpAndSettle();
    await t.runAsync(() async {
      final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 3);
      final d = await img.toByteData(format: ui.ImageByteFormat.png);
      File('/downloads/adminapp/teacher_sheet.png').writeAsBytesSync(d!.buffer.asUint8List());
    });
  });

  testWidgets('students_v2', (t) async {
    await shoot(t, 'students_v2', AdminShell(store: fixture(), service: AuthService(), account: account), tapText: 'الطلبة');
  });

  testWidgets('student_sheet', (t) async {
    await shoot(t, 'student_sheet', AdminShell(store: fixture(), service: AuthService(), account: account),
        tapText: 'الطلبة');
    await t.tap(find.text('عرض الملف').first);
    await t.pumpAndSettle();
    await t.runAsync(() async {
      final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 3);
      final d = await img.toByteData(format: ui.ImageByteFormat.png);
      File('/downloads/adminapp/student_sheet.png').writeAsBytesSync(d!.buffer.asUint8List());
    });
  });

  testWidgets('reports_v2', (t) async {
    await shoot(t, 'reports_v2', AdminReports(store: fixture()));
  });

  testWidgets('activity_v2', (t) async {
    await shoot(t, 'activity_v2', AdminActivity(store: fixture()));
  });

  testWidgets('settings_v2', (t) async {
    await shoot(t, 'settings_v2', AdminSettingsScreen(store: fixture()));
  });

  testWidgets('account_v2', (t) async {
    await shoot(t, 'account_v2', AdminAccount(store: fixture(), service: AuthService(), account: account));
  });
}
