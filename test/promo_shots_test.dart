import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:rafiq_app/admin_store.dart';
import 'package:rafiq_app/app_state.dart';
import 'package:rafiq_app/auth_service.dart';
import 'package:rafiq_app/models.dart';
import 'package:rafiq_app/screens/admin.dart';
import 'package:rafiq_app/screens/admin_login.dart';
import 'package:rafiq_app/screens/login.dart';
import 'package:rafiq_app/screens/portal.dart';
import 'package:rafiq_app/screens/requests.dart';
import 'package:rafiq_app/screens/shell.dart';
import 'package:rafiq_app/store.dart';
import 'package:rafiq_app/theme.dart';

/// Promo renders: full-resolution PNGs with realistic Arabic sample data.
final key = GlobalKey();

class FakePortal extends PortalSource {
  @override
  Future<PortalData?> fetch(String code, String regNo) async => null;

  @override
  Future<List<ModuleCard>> cards(Account a) async => const [
        ModuleCard(
          CatalogEntry(id: 't1', module: 'منهجية البحث العلمي', specialty: 'علوم إنسانية واجتماعية', year: 'ليسانس 2', groups: ['فوج 1'], code: 'RCH202'),
          CardState.approved,
          matched: true,
          research: 'أثر التكنولوجيا على التحصيل الدراسي',
          prof: 'د. رؤوف معيوف',
        ),
        ModuleCard(
          CatalogEntry(id: 't2', module: 'علم النفس التربوي', specialty: 'علوم إنسانية واجتماعية', year: 'ليسانس 2', groups: ['فوج 1'], code: 'PSY201'),
          CardState.pending,
          matched: true,
        ),
        ModuleCard(
          CatalogEntry(id: 't3', module: 'تاريخ الجزائر المعاصر', specialty: 'تاريخ', year: 'ليسانس 2', groups: ['فوج 3'], code: 'HIS110'),
          CardState.none,
        ),
      ];
}

Snapshot teacherSnap() {
  const course = Course(
    name: 'منهجية البحث العلمي',
    level: 'ليسانس 2',
    specialty: 'علوم إنسانية واجتماعية',
    semester: 'السداسي الثالث',
    unit: 'وحدة المنهجية',
    hours: '45 ساعة',
    coef: '3',
    credit: '5',
    portalCode: 'RCH202',
  );
  final students = <Student>[
    const Student(id: 's1', regNo: '2023110450', firstName: 'أمين', lastName: 'بوقرة', group: 'فوج 1', specialty: 'علوم إنسانية واجتماعية', year: 'ليسانس 2', email: 'a.bougherra@etu.dz'),
    const Student(id: 's2', regNo: '2023110471', firstName: 'ياسمين', lastName: 'بن عيسى', group: 'فوج 1', specialty: 'علوم إنسانية واجتماعية', year: 'ليسانس 2', email: 'y.benaissa@etu.dz'),
    const Student(id: 's3', regNo: '2023110488', firstName: 'محمد', lastName: 'زروقي', group: 'فوج 2', specialty: 'علوم إنسانية واجتماعية', year: 'ليسانس 2', email: 'm.zerrouki@etu.dz'),
    const Student(id: 's4', regNo: '2023110502', firstName: 'سارة', lastName: 'حمدي', group: 'فوج 2', specialty: 'علوم إنسانية واجتماعية', year: 'ليسانس 2', email: 's.hamdi@etu.dz'),
    const Student(id: 's5', regNo: '2023110519', firstName: 'إلياس', lastName: 'مزيان', group: 'فوج 3', specialty: 'علوم إنسانية واجتماعية', year: 'ليسانس 2', email: 'i.meziane@etu.dz'),
    const Student(id: 's6', regNo: '2023110530', firstName: 'نور الهدى', lastName: 'عمراني', group: 'فوج 3', specialty: 'علوم إنسانية واجتماعية', year: 'ليسانس 2', email: 'n.omrani@etu.dz'),
  ];
  final sessions = <Session>[
    const Session(id: 'x1', number: 1, date: '2026-10-07'),
    const Session(id: 'x2', number: 2, date: '2026-10-14'),
    const Session(id: 'x3', number: 3, date: '2026-10-21'),
    const Session(id: 'x4', number: 4, date: '2026-10-28'),
    const Session(id: 'x5', number: 5, date: '2026-11-04'),
  ];
  final attendance = <String, Map<String, AttStatus>>{
    's1': {'x1': AttStatus.present, 'x2': AttStatus.present, 'x3': AttStatus.present, 'x4': AttStatus.present, 'x5': AttStatus.present},
    's2': {'x1': AttStatus.present, 'x2': AttStatus.late, 'x3': AttStatus.present, 'x4': AttStatus.present, 'x5': AttStatus.present},
    's3': {'x1': AttStatus.absent, 'x2': AttStatus.present, 'x3': AttStatus.present, 'x4': AttStatus.present, 'x5': AttStatus.late},
    's4': {'x1': AttStatus.present, 'x2': AttStatus.present, 'x3': AttStatus.present, 'x4': AttStatus.absent, 'x5': AttStatus.present},
    's5': {'x1': AttStatus.present, 'x2': AttStatus.present, 'x3': AttStatus.late, 'x4': AttStatus.present, 'x5': AttStatus.present},
    's6': {'x1': AttStatus.present, 'x2': AttStatus.absent, 'x3': AttStatus.present, 'x4': AttStatus.present, 'x5': AttStatus.present},
  };
  final grades = <String, ManualGrades>{
    's1': const ManualGrades(research: 4.8, exam1: 3.6, exam2: 3.75, participation: 1.8),
    's2': const ManualGrades(research: 5.1, exam1: 4.0, exam2: 3.9, participation: 1.7),
    's3': const ManualGrades(research: 3.6, exam1: 2.75, exam2: 3.25, participation: 1.4),
    's4': const ManualGrades(research: 4.5, exam1: 3.4, exam2: 3.5, participation: 1.6),
    's5': const ManualGrades(research: 3.9, exam1: 3.1, exam2: 3.0, participation: 1.5),
    's6': const ManualGrades(research: 5.4, exam1: 4.25, exam2: 4.4, participation: 1.9),
  };
  return Snapshot(
    course: course,
    students: students,
    sessions: sessions,
    attendance: attendance,
    grades: grades,
  );
}

MemoryAdminStore adminFixture() {
  final s = MemoryAdminStore(uid: 'admin1');
  s.rows.addAll([
    const AccountRow(uid: 't1', role: 'teacher', name: 'رؤوف معيوف', email: 'r.maayouf@univ-msila.dz', approved: true),
    const AccountRow(uid: 't2', role: 'teacher', name: 'سامي بوزيد', email: 's.bouzid@univ-msila.dz'),
    const AccountRow(uid: 't3', role: 'teacher', name: 'أمينة قاسمي', email: 'a.kasmi@univ-msila.dz'),
    const AccountRow(uid: 'st1', role: 'student', name: 'أمين بوقرة', email: 'a.bougherra@etu.dz'),
    const AccountRow(uid: 'st2', role: 'student', name: 'ياسمين بن عيسى', email: 'y.benaissa@etu.dz'),
  ]);
  s.published.addAll(const [
    ModuleRow(module: 'منهجية البحث العلمي', specialty: 'علوم إنسانية واجتماعية', year: 'ليسانس 2', ownerUid: 't1', groups: ['فوج 1', 'فوج 2']),
    ModuleRow(module: 'علم النفس التربوي', specialty: 'علوم إنسانية واجتماعية', year: 'ليسانس 3', ownerUid: 't1', groups: ['فوج 1']),
    ModuleRow(module: 'تاريخ الجزائر', specialty: 'تاريخ', year: 'ليسانس 1', ownerUid: 't2', groups: ['فوج 3']),
  ]);
  s.catalog = const PlatformCatalog(
    specialties: ['علوم إنسانية واجتماعية', 'تاريخ', 'علم المكتبات', 'علوم إعلامية'],
    years: ['ليسانس 1', 'ليسانس 2', 'ليسانس 3', 'ماستر 1', 'ماستر 2'],
    groups: ['فوج 1', 'فوج 2', 'فوج 3', 'فوج 4'],
  );
  s.sent.addAll([
    Notice(id: 'n1', title: 'صيانة مجدولة للمنصة', text: 'المنصة متوقفة يوم الجمعة من 8 إلى 10 صباحا لأعمال الصيانة.', at: DateTime(2026, 12, 4)),
    Notice(id: 'n2', title: 'انطلاق التسجيلات', text: 'تسجيلات السداسي الثاني مفتوحة إلى غاية 20 ديسمبر.', at: DateTime(2026, 12, 1)),
  ]);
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

  Future<void> shoot(WidgetTester t, String name, Widget screen) async {
    t.view.physicalSize = const Size(1236, 2745);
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
    await t.runAsync(() async {
      final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 3);
      final d = await img.toByteData(format: ui.ImageByteFormat.png);
      Directory('/downloads/promo').createSync(recursive: true);
      File('/downloads/promo/$name.png').writeAsBytesSync(d!.buffer.asUint8List());
    });
  }

  Widget teacher(Widget child, AppState st) => ChangeNotifierProvider<AppState>.value(value: st, child: child);

  testWidgets('01_signin_main', (t) async {
    await shoot(t, '01_signin_main', AuthScreen(service: AuthService()));
  });

  testWidgets('02_student_home', (t) async {
    await shoot(
        t,
        '02_student_home',
        StudentHome(
          source: FakePortal(),
          account: const Account(role: 'student', first: 'أمين', last: 'بوقرة', bac: '2023110450'),
        ));
  });

  testWidgets('03_student_results', (t) async {
    final data = PortalData(
      course: 'منهجية البحث العلمي · ليسانس 2',
      announcements: const [],
      record: {
        'firstName': 'أمين بوقرة',
        'group': 'فوج 1',
        'attendanceRate': 0.94,
        'average': 15.85,
        'prof': {
          'name': 'د. رؤوف معيوف',
          'title': 'أستاذ محاضر أ · علوم إنسانية واجتماعية',
          'bio': 'باحث في المنهجية ومناهج البحث الميداني.',
        },
        'research': 4.8,
        'exam1': 3.6,
        'exam2': 3.75,
        'participation': 1.8,
        'attendancePoints': 1.9,
        'sessions': {
          '1': 'present',
          '2': 'present',
          '3': 'present',
          '4': 'late',
          '5': 'present',
        },
      },
    );
    await shoot(t, '03_student_results', StudentPortalScreen(source: FakePortal(), preview: data, regNo: '2023110450', code: 'RCH202'));
  });

  testWidgets('04_teacher_dashboard', (t) async {
    final st = AppState(MemoryStore(teacherSnap()));
    await shoot(t, '04_teacher_dashboard', teacher(TeacherShell(email: 'r.maayouf@univ-msila.dz'), st));
  });

  testWidgets('05_teacher_students', (t) async {
    final st = AppState(MemoryStore(teacherSnap()));
    await shoot(t, '05_teacher_students', teacher(TeacherShell(email: 'r.maayouf@univ-msila.dz', initial: 1), st));
  });

  testWidgets('10_teacher_requests', (t) async {
    final store = MemoryStore(teacherSnap());
    store.requests.addAll(const [
      JoinRequest(uid: 'u1', bac: '2023110450', name: 'أمين بوقرة', first: 'أمين', last: 'بوقرة', group: 'فوج 1', specialty: 'علوم إنسانية واجتماعية', year: 'ليسانس 2'),
      JoinRequest(uid: 'u2', bac: '2023110471', name: 'ياسمين بن عيسى', first: 'ياسمين', last: 'بن عيسى', group: 'فوج 1', specialty: 'علوم إنسانية واجتماعية', year: 'ليسانس 2'),
      JoinRequest(uid: 'u3', bac: '2023110488', name: 'محمد زروقي', first: 'محمد', last: 'زروقي', group: 'فوج 2', specialty: 'علوم إنسانية واجتماعية', year: 'ليسانس 2'),
    ]);
    final st = AppState(store);
    await shoot(t, '10_teacher_requests', teacher(const RequestsScreen(), st));
  });

  testWidgets('06_signin_manager', (t) async {
    await shoot(t, '06_signin_manager', AdminLoginScreen(service: AuthService()));
  });

  testWidgets('07_manager_dashboard', (t) async {
    await shoot(
      t,
      '07_manager_dashboard',
      AdminShell(store: adminFixture(), service: AuthService(), account: const Account(role: 'admin', first: 'رؤوف', last: 'معيوف')),
    );
  });

  testWidgets('08_manager_notices', (t) async {
    await shootTab(t, '08_manager_notices',
        AdminShell(store: adminFixture(), service: AuthService(), account: const Account(role: 'admin', first: 'رؤوف', last: 'معيوف')),
        'الإعلانات');
  });

  testWidgets('09_manager_catalog', (t) async {
    await shootTab(t, '09_manager_catalog',
        AdminShell(store: adminFixture(), service: AuthService(), account: const Account(role: 'admin', first: 'رؤوف', last: 'معيوف')),
        'الكتالوج');
  });
}

Future<void> shootTab(WidgetTester t, String name, Widget screen, String tab) async {
  t.view.physicalSize = const Size(1236, 2745);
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
  await t.tap(find.text(tab).last);
  await t.pumpAndSettle();
  await t.runAsync(() async {
    final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 3);
    final d = await img.toByteData(format: ui.ImageByteFormat.png);
    Directory('/downloads/promo').createSync(recursive: true);
    File('/downloads/promo/$name.png').writeAsBytesSync(d!.buffer.asUint8List());
  });
}
