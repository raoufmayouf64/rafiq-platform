import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:excel/excel.dart';
import 'package:flutter/rendering.dart';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'sample.dart';
import 'package:rafiq_app/main.dart' show profileGate, ProfileGate;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:rafiq_app/app_state.dart';
import 'package:rafiq_app/calc.dart';
import 'package:rafiq_app/excel_io.dart';
import 'package:rafiq_app/models.dart';
import 'package:rafiq_app/auth_service.dart';
import 'package:rafiq_app/screens/attendance.dart';
import 'package:rafiq_app/screens/login.dart';
import 'package:rafiq_app/screens/more.dart';
import 'package:rafiq_app/screens/portal.dart';
import 'package:rafiq_app/screens/requests.dart';
import 'package:rafiq_app/screens/research_mgmt.dart';
import 'package:rafiq_app/screens/shell.dart';
import 'package:rafiq_app/store.dart';
import 'package:rafiq_app/theme.dart';
import 'package:rafiq_app/update_check.dart';

final shotsDir = Platform.environment['SHOTS'];
final key = GlobalKey();

Future<void> loadFonts() async {
  final l = FontLoader('Tajawal');
  for (final f in ['Regular', 'Medium', 'Bold']) {
    l.addFont(rootBundle.load('assets/fonts/Tajawal-$f.ttf'));
  }
  await l.load();
  final ic = FontLoader('MaterialIcons')
    ..addFont(File('test/fonts/MaterialIcons-Regular.otf').readAsBytes().then((b) => ByteData.view(b.buffer)));
  await ic.load();
}

Widget host(Widget child) => RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
        home: child,
      ),
    );

Future<void> shot(WidgetTester t, String name) async {
  if (shotsDir == null) return;
  await t.runAsync(() async {
    final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 2);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    File('$shotsDir/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(data!.buffer.asUint8List());
  });
}

Future<AppState> seeded() async {
  final store = MemoryStore();
  final app = AppState(store);
  await app.loadSample();
  await Future<void>.delayed(const Duration(milliseconds: 10));
  final s = app.snap;
  // Deterministic marks and grades.
  for (var i = 0; i < s.students.length; i++) {
    for (var j = 0; j < s.sessions.length; j++) {
      final v = (i * 7 + j * 3) % 11;
      final st = v == 0
          ? AttStatus.absent
          : v == 1
              ? AttStatus.late
              : v == 2 && i % 4 == 0
                  ? AttStatus.excused
                  : AttStatus.present;
      if (st != AttStatus.present) await store.setAttendance(s.students[i].id, s.sessions[j].id, st);
    }
    if (i != 5) {
      await store.saveGrades(
        s.students[i].id,
        ManualGrades(
          research: 1.0 + (i % 6) * 0.8,
          exam1: 0.5 + (i % 5) * 0.9,
          exam2: 1.0 + (i % 4),
          participation: (i % 5) * 0.5,
        ),
      );
    }
  }
  await store.saveCourse(app.snap.course.copyWith(
    portalCode: 'k7m2xq4p',
    announcements: const [Announcement('تذكير: تسليم البحوث قبل نهاية الشهر', '2026-12-01')],
  ));
  await Future<void>.delayed(const Duration(milliseconds: 10));
  return app;
}

FilledButton tester(WidgetTester t, Key k) => t.widget<FilledButton>(find.byKey(k));

void main() {
  emptyCatalogTests();
  cardShotTests();
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(loadFonts);

  Future<void> pumpShell(WidgetTester t, AppState app, int tab) async {
    t.view.physicalSize = const Size(1080, 2000);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    await t.pumpWidget(host(ChangeNotifierProvider.value(
      value: app,
      child: TeacherShell(initial: tab, email: 'teacher@example.com', onSignOut: () async {}),
    )));
    await t.pump(const Duration(milliseconds: 100));
  }

  testWidgets('login and sign-up screens validate input', (t) async {
    t.view.physicalSize = const Size(1080, 2200);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    await t.pumpWidget(host(AuthScreen(service: FirebaseAuthService(catalogLoader: () async => const [
      CatalogEntry(id: 'tA', module: 'منهجية البحث العلمي', specialty: 'علم الاجتماع', year: 'ليسانس 2', groups: ['فوج 1', 'فوج 2']),
      CatalogEntry(id: 'tB', module: 'علم النفس العام', specialty: 'علم النفس', year: 'ليسانس 1', groups: ['فوج 1']),
    ]))));
    await shot(t, '01_login');
    // Switch to teacher sign-up and try a non-academic address.
    await t.tap(find.text('إنشاء حساب جديد'));
    await t.pump();
    expect(find.text('إنشاء حساب أستاذ'), findsOneWidget);
    final fields = find.byType(TextField);
    await t.enterText(fields.at(0), 'سارة');
    await t.enterText(fields.at(1), 'حداد');
    await t.enterText(fields.at(2), 'sara@gmail.com');
    await t.enterText(fields.at(3), 'longenough1');
    await t.tap(find.text('إنشاء الحساب'));
    await t.pump();
    expect(find.textContaining('univ-msila.dz'), findsOneWidget);
    await t.pump(const Duration(milliseconds: 400));
    await shot(t, '01b_signup_teacher');
    // Student sign-up needs a bac number.
    await t.tap(find.text('طالب'));
    await t.pump();
    expect(find.text('رقم التسجيل'), findsOneWidget);
    await t.enterText(find.byType(TextField).at(3), 'student@gmail.com');
    await t.ensureVisible(find.text('إنشاء الحساب'));
    await t.tap(find.text('إنشاء الحساب'));
    await t.pump();
    expect(find.textContaining('رقم تسجيل'), findsWidgets);
    await t.pump(const Duration(milliseconds: 400));
    // The tree is the only way in: no free-text specialty, no year of his own,
    // no group field.
    for (final l in ['التخصص', 'الفوج', 'السنة']) {
      expect(find.widgetWithText(TextField, l), findsNothing);
    }
    expect(find.textContaining('هيكل الجامعة'), findsWidgets);
    await shot(t, '01c_signup_student');
  });

  test('profile gate: no endless spinner for an account without profile', () {
    expect(profileGate(loading: true, hasProfile: false), ProfileGate.loading);
    expect(profileGate(loading: false, hasProfile: false, accountAge: const Duration(seconds: 5)), ProfileGate.loading);
    expect(profileGate(loading: false, hasProfile: false, accountAge: const Duration(days: 40)), ProfileGate.missing);
    expect(profileGate(loading: false, hasProfile: false), ProfileGate.missing);
    expect(profileGate(loading: false, hasProfile: true), ProfileGate.ok);
  });

  test('catalog entry matches specialty, year and group', () {
    const e = CatalogEntry(id: 'a', module: 'm', specialty: 's', year: 'y', groups: ['1', '2'], code: 'c');
    expect(e.matches(specialty: 's', year: 'y', group: '2'), isTrue);
    expect(e.matches(specialty: 's', year: 'y', group: '3'), isFalse);
    expect(e.matches(specialty: 'x', year: 'y', group: '1'), isFalse);
    expect(e.matches(specialty: 's', year: 'z', group: '1'), isFalse);
  });

  test('matching keys', () {
    expect(Student.groupKey('فوج 1'), Student.groupKey('1'));
    expect(Student.groupKey('Groupe 2'), Student.groupKey('٢'));
    expect(Student.normKey('أُستاذ'), Student.normKey('استاذ'));
  });

  test('email rules', () {
    expect(isAcademicDzEmail('a.b@univ-oran1.dz'), isTrue);
    expect(isAcademicDzEmail('a@esi.dz'), isTrue);
    expect(isAcademicDzEmail('a@gmail.com'), isFalse);
    expect(isAcademicDzEmail('a@example.dz'), isFalse);
    expect(isValidBac('20241001'), isTrue);
    expect(isValidBac('12'), isFalse);
    expect(isValidEmail('x@y.com'), isTrue);
    expect(isValidEmail('x@y'), isFalse);
  });

  testWidgets('dashboard shows KPIs and alerts', (t) async {
    final app = (await t.runAsync(seeded))!;
    await pumpShell(t, app, 0);
    expect(find.text('الطلبة المسجلون'), findsOneWidget);
    expect(find.text('12'), findsWidgets);
    // The dashboard is taller now, so the alerts card sits below the fold and
    // is not built until the list scrolls to it.
    await t.scrollUntilVisible(find.text('تنبيهات'), 300, scrollable: find.byType(Scrollable).first);
    expect(find.text('تنبيهات'), findsOneWidget);
    await shot(t, '02_dashboard');
  });

  testWidgets('group cards: total adds up and the unassigned card opens', (t) async {
    final app = (await t.runAsync(seeded))!;
    await app.store.saveStudent(Student(
      id: '', regNo: '20249001', lastName: 'زيدان', firstName: 'مراد', group: '',
    ));
    await pumpShell(t, app, 1);
    // Twelve seeded students in two groups, plus one with no group.
    expect(find.text('13'), findsOneWidget);
    // two group cards of 6, plus the unassigned card of 1
    expect(find.text('طالباً'), findsNWidgets(3));
    expect(find.text('6'), findsNWidgets(2));
    expect(find.text('بلا فوج'), findsOneWidget);
    await shot(t, '03b_students_groups_ungrouped');
    await t.tap(find.text('بلا فوج'));
    await t.pumpAndSettle();
    expect(find.text('زيدان مراد'), findsOneWidget);
    expect(find.text('بن عيسى أمين'), findsNothing);
    await shot(t, '03c_students_ungrouped');
    await t.tap(find.byTooltip('كل الأفواج'));
    await t.pumpAndSettle();
    await t.tap(find.text('كل الطلبة'));
    await t.pumpAndSettle();
    expect(find.text('بن عيسى أمين'), findsOneWidget);
    // He sorts last and is off-screen; search proves he is in the all list.
    await t.enterText(find.byType(TextField).first, 'زيدان');
    await t.pump();
    expect(find.text('زيدان مراد'), findsOneWidget);
    expect(find.text('بن عيسى أمين'), findsNothing);
  });

  testWidgets('students list, search and group filter', (t) async {
    final app = (await t.runAsync(seeded))!;
    await pumpShell(t, app, 1);
    // The tab opens on one card per group now, not on the flat list.
    expect(find.text('فوج 1'), findsOneWidget);
    expect(find.text('فوج 2'), findsOneWidget);
    await shot(t, '03_students_groups');
    await t.tap(find.text('فوج 1'));
    await t.pumpAndSettle();
    expect(find.text('بن عيسى أمين'), findsOneWidget);
    await t.enterText(find.byType(TextField).first, 'حداد');
    await t.pump();
    expect(find.text('بن عيسى أمين'), findsNothing);
    expect(find.text('حداد سارة'), findsOneWidget);
    await t.enterText(find.byType(TextField).first, '');
    await t.pump();
    await shot(t, '03_students');
  });

  testWidgets('add student sheet saves specialty and year', (t) async {
    final app = (await t.runAsync(seeded))!;
    await pumpShell(t, app, 1);
    t.view.physicalSize = const Size(1080, 3000);
    t.view.devicePixelRatio = 2.0;
    await t.pump();
    await t.tap(find.byType(FloatingActionButton));
    await t.pumpAndSettle();
    expect(find.text('إضافة طالب'), findsOneWidget);
    expect(find.text('التخصص'), findsOneWidget);
    expect(find.text('السنة'), findsOneWidget);
    final fields = find.byType(TextFormField);
    await t.enterText(fields.at(0), '99001122'); // رقم التسجيل
    await t.enterText(fields.at(1), 'بوقرة'); // اللقب
    await t.enterText(fields.at(2), 'ياسين'); // الاسم
    await t.enterText(fields.at(3), '3'); // الفوج (مطلوب)
    await t.enterText(fields.at(4), 'علم النفس'); // التخصص
    await t.tap(find.text('السنة'));
    await t.pumpAndSettle();
    await t.tap(find.text('ماستر 1').last);
    await t.pumpAndSettle();
    await t.pump(const Duration(milliseconds: 400));
    await shot(t, '03b_add_student');
    await t.tap(find.text('حفظ'));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await t.pumpAndSettle();
    final st = app.snap.students.firstWhere((x) => x.regNo == '99001122');
    expect(st.firstName, 'ياسين');
    expect(st.specialty, 'علم النفس');
    expect(st.year, 'ماستر 1');
    expect(find.text('تم حفظ الطالب'), findsOneWidget);
  });

  testWidgets('attendance: day strip, status button opens a sheet with choices', (t) async {
    final app = (await t.runAsync(seeded))!;
    await pumpShell(t, app, 2);
    final st = app.snap.students.first;
    final sess = [...app.snap.sessions]..sort((a, b) => a.number.compareTo(b.number));
    // The screen shows this student's group's sessions, not the module's.
    final mine = sess.where((x) => x.groups.isEmpty || x.groups.contains(st.group)).toList();
    expect(find.byKey(const ValueKey('day-strip')), findsOneWidget);
    await t.pump(const Duration(milliseconds: 400));
    await shot(t, '04_attendance');
    await t.tap(find.byKey(ValueKey('status-${st.id}')));
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('حاضر'), findsWidgets);
    expect(find.text('غائب'), findsWidgets);
    expect(find.byKey(const ValueKey('opt-late')), findsNothing);
    expect(find.byKey(const ValueKey('opt-dropped')), findsNothing);
    expect(find.text('مبرر'), findsWidgets);
    await shot(t, '04b_attendance_sheet');
    await t.tap(find.byKey(const ValueKey('opt-excused')));
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(milliseconds: 400));
    expect(app.snap.attendance[st.id]![mine.last.id], AttStatus.excused);
    await t.tap(find.byKey(const ValueKey('mark-all')));
    await t.pump(const Duration(milliseconds: 300));
    expect(app.snap.attendance[st.id]![mine.last.id], AttStatus.present);
    // Another day from the strip.
    await t.tap(find.byKey(ValueKey('day-${sess[sess.length - 2].number}')));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('الحصة ${sess[sess.length - 2].number}'), findsOneWidget);
  });

  testWidgets('attendance register Excel import: parse, preview, apply', (t) async {
    final app = (await t.runAsync(seeded))!;
    final snap = app.snap;
    // Round trip: the app's own export parses cleanly with zero changes.
    final p0 = parseRegister(attendanceXlsx(snap), snap);
    expect(p0.matchedStudents, snap.students.length);
    expect(p0.matchedSessions, snap.sessions.length);
    expect(p0.problems, isEmpty);
    expect(p0.changedCells, 0);

    // A hand-edited file: one changed status, one bad value, one unknown student.
    final st0 = snap.students.first;
    final x0 = snap.sessions.first;
    final cur = Calc.statusOf(snap, st0.id, x0.id);
    final newStatus = cur == AttStatus.present ? AttStatus.absent : AttStatus.present;
    final book = Excel.createExcel();
    final sheet = book[book.getDefaultSheet()!];
    sheet.appendRow([TextCellValue('رقم التسجيل'), TextCellValue('الاسم الكامل'), TextCellValue('حصة 1')]);
    sheet.appendRow([TextCellValue(st0.regNo), TextCellValue(st0.fullName), TextCellValue(newStatus.label)]);
    sheet.appendRow([TextCellValue('999999'), TextCellValue('مجهول'), TextCellValue('حاضر')]);
    sheet.appendRow([TextCellValue(snap.students[1].regNo), TextCellValue('x'), TextCellValue('xyz')]);
    final p1 = parseRegister(Uint8List.fromList(book.encode()!), snap);
    expect(p1.matchedStudents, 2);
    expect(p1.matchedSessions, 1);
    expect(p1.changedCells, 1);
    expect(p1.problems.length, 2);

    // Apply the changed cells through the store.
    await t.runAsync(() async {
      for (final c in p1.cells.where((c) => c.changed)) {
        await app.store.setAttendance(c.studentId, c.sessionId, c.status);
      }
    });
    await t.pump();
    expect(Calc.statusOf(app.snap, st0.id, x0.id), newStatus);

    // Preview dialog shows the counts and the problems before applying.
    await pumpShell(t, app, 2);
    final ctx = t.element(find.text('سجل الحضور'));
    unawaited(showDialog<bool>(context: ctx, builder: (_) => RegisterPreview(p: p1)));
    await t.pumpAndSettle();
    expect(find.text('استيراد سجل الحضور'), findsOneWidget);
    expect(find.text('تعديلات ستُطبق: 1'), findsOneWidget);
    await t.pump(const Duration(milliseconds: 400));
    await shot(t, '04b_register_import');
  });

  testWidgets('grades list and editor rejects out-of-range', (t) async {
    final app = (await t.runAsync(seeded))!;
    await pumpShell(t, app, 3);
    // student 5 has no grades; his card sits below the fold now
    await t.scrollUntilVisible(find.text('قيد الرصد'), 220,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('قيد الرصد'), findsOneWidget);
    await shot(t, '05_grades');
    await t.tap(find.text('قادري إيمان'));
    await t.pumpAndSettle();
    final fields = find.byType(TextFormField);
    await t.enterText(fields.at(0), '7');
    await t.tap(find.text('حفظ'));
    await t.pump();
    expect(find.text('بين 0 و 6'), findsOneWidget);
    await t.enterText(fields.at(0), '4');
    await t.enterText(fields.at(1), '3');
    await t.enterText(fields.at(2), '2.5');
    await t.enterText(fields.at(3), '1.5');
    await t.tap(find.text('حفظ'));
    await t.pumpAndSettle();
    final id = app.snap.students[5].id;
    expect(app.snap.grades[id]!.research, 4);
    expect(find.text('قيد الرصد'), findsNothing);
  });

  testWidgets('module mark on criteria scales: worked example 14.00', (t) async {
    Future<AppState> fixture() async {
      final store = MemoryStore();
      final app = AppState(store);
      await store.replaceStudents(const [
        Student(id: '', regNo: '99001122', firstName: 'ياسين', lastName: 'بوقرة', group: 'فوج 1'),
      ], replace: true);
      final now = DateTime.now();
      for (var i = 0; i < 4; i++) {
        await app.addSession(now.subtract(Duration(days: 7 * (3 - i))));
      }
      final id = app.snap.students.first.id;
      // Unmarked sessions count as present, so attendance is 2/2.
      await store.saveGrades(id, const ManualGrades(research: 4, exam1: 3.5, exam2: 3, participation: 1.5));
      await Future<void>.delayed(const Duration(milliseconds: 10));
      return app;
    }

    final app = (await t.runAsync(fixture))!;
    await pumpShell(t, app, 3);
    // 4 + 3.5 + 3 + 1.5 + 2 = 14.00
    expect(find.text('14.00'), findsOneWidget);
    expect(find.text('4.00'), findsOneWidget);
    expect(find.text('3.50'), findsOneWidget);
    expect(find.text('3.00'), findsOneWidget);
    expect(find.text('1.50'), findsOneWidget);
    expect(find.text('2.00'), findsOneWidget);
    await shot(t, '05b_weighted_average');
    await t.tap(find.text('بوقرة ياسين'));
    await t.pumpAndSettle();
    expect(find.text('البحوث (من 6)'), findsOneWidget);
    expect(find.text('المشاركة (من 2)'), findsOneWidget);
    await t.pump(const Duration(milliseconds: 400));
    await shot(t, '05c_grade_weights');
  });

  testWidgets('course screen and settings', (t) async {
    final app = (await t.runAsync(seeded))!;
    t.view.physicalSize = const Size(1080, 6000);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    await t.pumpWidget(host(ChangeNotifierProvider.value(value: app, child: const CourseScreen())));
    await t.pump();
    expect(find.text('منهجية البحث العلمي'), findsOneWidget);
    await shot(t, '06_course');
    await t.pumpWidget(host(ChangeNotifierProvider.value(value: app, child: SettingsScreen(onSignOut: () async {}))));
    await t.pump();
    // The portal code is internal now: it is never shown to the teacher.
    expect(find.text('k7m2xq4p'), findsNothing);
    expect(find.text('من هو الرفيق', skipOffstage: false), findsNothing);
    expect(find.text('نسخة احتياطية JSON', skipOffstage: false), findsNothing);
    expect(find.text('مسح الحصص والنقاط', skipOffstage: false), findsNothing);
    expect(find.text('إعادة تعيين ربط طالب', skipOffstage: false), findsNothing);
    updateFetcher = () async => {'build': kBuildNumber + 1, 'version': '9.9.9', 'url': 'https://example.com/a.apk'};
    expect((await t.runAsync(checkForUpdate))?.version, '9.9.9');
    updateFetcher = () async => {'build': kBuildNumber, 'url': 'https://example.com/a.apk'};
    expect(await t.runAsync(checkForUpdate), isNull);
    updateFetcher = () async => throw StateError('offline');
    expect(await t.runAsync(checkForUpdate), isNull);
    expect((await t.runAsync(checkUpdate))?.state, UpdateState.failed);
    updateFetcher = () async => {'build': kBuildNumber, 'url': 'https://example.com/a.apk'};
    expect((await t.runAsync(checkUpdate))?.state, UpdateState.upToDate);
    expect(isDirectApk('https://github.com/x/y/releases/download/v1/a.apk'), isTrue);
    expect(isDirectApk('https://gofile.io/d/abc'), isFalse);
    expect(find.text('شروط ظهور المقياس للطلبة:'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle), findsWidgets);
    await shot(t, '07_settings');
    await pumpShell(t, app, 0);
    expect(find.text('المزيد'), findsNothing); // no More tab any more
    expect(find.byType(NavigationDestination), findsNWidgets(4));
  });

  testWidgets('update dialog downloads and installs', (t) async {
    final calls = <String>[];
    apkDownloader = (url, on, {md5 = '', size = 0}) async {
      on(0.5);
      calls.add('dl:$url');
      return '/tmp/x.apk';
    };
    apkInstaller = (path) async => calls.add('install:$path');
    await t.pumpWidget(host(Builder(builder: (c) => TextButton(
        onPressed: () => showUpdateDialog(c, const UpdateInfo(99, '9.9.9', 'https://e.com/a.apk', 'ملاحظات')),
        child: const Text('go')))));
    await t.tap(find.text('go'));
    await t.pumpAndSettle();
    expect(find.text('تحديث جديد متوفر'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('update-go')));
    await t.pumpAndSettle();
    expect(calls, ['dl:https://e.com/a.apk', 'install:/tmp/x.apk']);
    apkDownloader = (u, o, {md5 = '', size = 0}) async => throw StateError('x');
    await t.tap(find.text('go'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('update-go')));
    await t.pumpAndSettle();
    expect(find.text('إعادة المحاولة'), findsOneWidget);
  });

  testWidgets('student portal form and view', (t) async {
    t.view.physicalSize = const Size(1080, 2000);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    final app = (await t.runAsync(seeded))!;
    final st = app.snap.students[0];
    final rec = portalRecord(app.snap, st);
    final data = PortalData(
        course: 'منهجية البحث العلمي',
        announcements: app.snap.course.announcements,
        record: rec);
    await t.pumpWidget(host(StudentPortalScreen(source: _Fake(data))));
    await shot(t, '08_portal_form');
    await t.enterText(find.byType(TextField).at(0), 'k7m2xq4p');
    await t.enterText(find.byType(TextField).at(1), st.regNo);
    await t.tap(find.text('عرض نتائجي'));
    await t.pumpAndSettle();
    expect(find.text('نسبة حضورك'), findsOneWidget);
    expect(find.textContaining(st.lastName), findsNothing);
    await shot(t, '09_portal_view');
  });

  testWidgets('teacher drawer: open, navigate, entries', (t) async {
    final app = (await t.runAsync(seeded))!;
    await pumpShell(t, app, 0);
    await shot(t, '10_home_closed');
    // Open via the AppBar hamburger (right side in RTL).
    await t.tap(find.byIcon(Icons.menu));
    await t.pumpAndSettle();
    // The head is the logo, the name, the role pill and the course line; the
    // account address is no longer printed there.
    expect(find.text('أستاذ'), findsWidgets);
    for (final label in ['الرئيسية', 'الطلبة', 'الحضور', 'علامة المراقبة المستمرة', 'التعريف بالمقياس', 'الإعدادات', 'تسجيل الخروج']) {
      expect(find.text(label), findsWidgets, reason: label);
    }
    await t.pump(const Duration(milliseconds: 400));
    await shot(t, '10b_drawer_open');
    // Navigate to الطلبة from the drawer.
    await t.tap(find.descendant(of: find.byType(Drawer), matching: find.text('الطلبة')));
    await t.pumpAndSettle();
    expect(find.byType(Drawer), findsNothing); // drawer closed
    // The Students tab opens on the group cards now.
    expect(find.text('فوج 1'), findsOneWidget);
    expect(find.text('كل الطلبة'), findsOneWidget);
  });

  Future<void> pumpResearch(WidgetTester t, AppState app) async {
    t.view.physicalSize = const Size(1080, 2600);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    await t.pumpWidget(host(ChangeNotifierProvider.value(
        value: app, child: const ResearchMgmtScreen())));
    await t.pump(const Duration(milliseconds: 400));
  }

  Future<void> settle(WidgetTester t) async {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await t.pumpAndSettle();
  }

  testWidgets('research management: design A, mark flows to grades, add', (t) async {
    final app = (await t.runAsync(seeded))!;
    await t.runAsync(() async {
      final s = app.snap;
      final g1 = s.students.where((x) => x.group == 'فوج 1').toList();
      final g2 = s.students.where((x) => x.group == 'فوج 2').toList();
      await app.store.saveCourse(s.course.copyWith(researches: [
        Research(id: 'r1', title: 'المنهج التجريبي في التعليم', group: 'فوج 1',
            studentIds: [g1[0].id, g1[1].id], due: '2026-12-20', status: ResStatus.inProgress),
        Research(id: 'r2', title: 'دراسة حالة مؤسسة ناشئة', group: 'فوج 1',
            studentIds: [g1[2].id], due: '2026-12-18', status: ResStatus.submitted),
        Research(id: 'r3', title: 'المنهج الوصفي التحليلي', group: 'فوج 2',
            studentIds: [g2[0].id, g2[1].id, g2[2].id], due: '2026-12-22',
            status: ResStatus.graded, mark: 4.5),
        Research(id: 'r4', title: 'قياس رضا الطلبة', group: 'فوج 2',
            studentIds: [g2[3].id], status: ResStatus.notStarted),
      ]));
      await Future<void>.delayed(const Duration(milliseconds: 10));
    });
    await pumpResearch(t, app);
    expect(find.text('50%'), findsOneWidget);
    expect(find.text('2 من 4'), findsOneWidget);
    expect(find.text('توزيع تلقائي'), findsOneWidget);
    expect(find.text('إرسال إشعار بالعناوين'), findsOneWidget);
    expect(find.text('المنهج التجريبي في التعليم'), findsOneWidget);
    expect(find.text('فريق من 2 · التسليم 20/12/2026'), findsOneWidget);
    await shot(t, '11_research_mgmt');

    // Expand the solo row, enter a mark: flows to grades and sets graded.
    final solo = app.snap.students.where((x) => x.group == 'فوج 1').toList()[2];
    await t.tap(find.text('دراسة حالة مؤسسة ناشئة'));
    await t.pumpAndSettle();
    await shot(t, '11a_research_expanded');
    await t.enterText(find.byKey(const ValueKey('mark-r2')), '5');
    await t.tap(find.byKey(const ValueKey('save-mark-r2')));
    await settle(t);
    expect(app.snap.grades[solo.id]!.research, 5.0);
    final r2 = app.course.researches.firstWhere((x) => x.id == 'r2');
    expect(r2.mark, 5.0);
    expect(r2.status, ResStatus.graded);

    // Out-of-range mark is rejected.
    await t.enterText(find.byKey(const ValueKey('mark-r2')), '7');
    // The taller field and button of the design system push the row's save
    // button down; scroll it into view before tapping, as a thumb would.
    await t.ensureVisible(find.byKey(const ValueKey('save-mark-r2')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('save-mark-r2')));
    await t.pumpAndSettle();
    expect(find.text('العلامة بين 0 و 6'), findsOneWidget);
    expect(app.course.researches.firstWhere((x) => x.id == 'r2').mark, 5.0);

    // Rubric: six criteria, 1 point each; the total becomes the research mark.
    await t.ensureVisible(find.byKey(const ValueKey('rubric-r2')));
    await t.tap(find.byKey(const ValueKey('rubric-r2')));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('rb-save')), findsOneWidget);
    expect(tester(t, const ValueKey('rb-save')).onPressed, isNull);
    for (final c in ['rb-0-1', 'rb-1-1', 'rb-2-1', 'rb-3-1', 'rb-4-1', 'rb-5-0']) {
      await t.ensureVisible(find.byKey(ValueKey(c)));
      await t.tap(find.byKey(ValueKey(c)));
      await t.pump();
    }
    expect(find.text('المجموع: 5 / 6'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('rb-save')));
    await settle(t);
    final r2b = app.course.researches.firstWhere((x) => x.id == 'r2');
    expect(r2b.mark, 5.0);
    expect(r2b.scores, [1.0, 1.0, 1.0, 1.0, 1.0, 0.0]);
    expect(app.snap.grades[solo.id]!.research, 5.0);
    final rec = portalRecord(app.snap, solo);
    expect(((rec['researchInfo'] as Map)['rubric'] as List).length, 6);
    // Breakdown saved by the older build with a half point: flagged, mark untouched, not shown to students.
    await t.runAsync(() async {
      final c = app.course;
      await app.store.saveCourse(c.copyWith(researches: [
        for (final x in c.researches) x.id == 'r2' ? x.copyWith(scores: [1.0, 1.0, 1.0, 1.0, 0.5, 0.0]) : x
      ]));
      await Future<void>.delayed(const Duration(milliseconds: 10));
    });
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('review-r2')), findsOneWidget);
    expect(app.course.researches.firstWhere((x) => x.id == 'r2').mark, 5.0);
    expect((portalRecord(app.snap, solo)['researchInfo'] as Map).containsKey('rubric'), isFalse);
    await t.ensureVisible(find.byKey(const ValueKey('rubric-r2')));
    await t.tap(find.byKey(const ValueKey('rubric-r2')));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('rb-review')), findsOneWidget);
    expect(tester(t, const ValueKey('rb-save')).onPressed, isNull);
    await t.tapAt(const Offset(5, 5));
    await t.pumpAndSettle();
    // A different manual mark clears the stale breakdown.
    await t.enterText(find.byKey(const ValueKey('mark-r2')), '3');
    await t.tap(find.byKey(const ValueKey('save-mark-r2')));
    await settle(t);
    expect(app.course.researches.firstWhere((x) => x.id == 'r2').scores, isEmpty);
    expect(app.snap.grades[solo.id]!.research, 3.0);
    // Edit the criteria wording.
    await t.ensureVisible(find.byKey(const ValueKey('act-rubric')));
    await t.tap(find.byKey(const ValueKey('act-rubric')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const ValueKey('rt-0')), 'معيار معدل');
    await t.tap(find.byKey(const ValueKey('rt-save')));
    await settle(t);
    expect(app.course.rubric[0].title, 'معيار معدل');
    expect(app.course.rubric.length, 6);
    // Put the mark back for the rest of the flow.
    await t.enterText(find.byKey(const ValueKey('mark-r2')), '5');
    await t.tap(find.byKey(const ValueKey('save-mark-r2')));
    await settle(t);

    // Status chip tap.
    await t.tap(find.byKey(const ValueKey('st-r2-submitted')));
    await settle(t);
    expect(app.course.researches.firstWhere((x) => x.id == 'r2').status, ResStatus.submitted);

    // Add dialog.
    await t.tap(find.text('بحث جديد'));
    await t.pumpAndSettle();
    expect(find.text('عنوان البحث'), findsOneWidget);
    await t.enterText(
        find.descendant(of: find.byType(BottomSheet), matching: find.byType(TextFormField)),
        'بحث ميداني جديد');
    final g1ids = app.snap.students.where((x) => x.group == 'فوج 1').toList();
    await t.tap(find.byKey(ValueKey('pick-${g1ids[4].id}')));
    await t.pump();
    await shot(t, '11b_research_add');
    await t.ensureVisible(find.byKey(const ValueKey('save-research')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('save-research')));
    await settle(t);
    expect(app.course.researches.length, 5);
    expect(app.course.researches.last.studentIds, [g1ids[4].id]);

    final book = Excel.decodeBytes(researchesXlsx(app.snap));
    expect(book.tables.values.first.rows.length, 5 + 1);
  });

  testWidgets('research topics, one per team inside each group, notice', (t) async {
    final app = (await t.runAsync(seeded))!;
    final topics = [Topic(title: 'المنهج التجريبي'), Topic(title: 'المنهج الوصفي'), Topic(title: 'دراسة حالة')];
    await t.runAsync(() async {
      final course = app.course.copyWith(topics: topics, researchTitles: [for (final x in topics) x.title]);
      final snap = Snapshot(
        course: course,
        students: app.snap.students,
        sessions: app.snap.sessions,
        attendance: app.snap.attendance,
        grades: app.snap.grades,
      );
      await app.store.saveCourse(course.copyWith(researches: Calc.distributeResearches(snap)));
      await Future<void>.delayed(const Duration(milliseconds: 10));
    });
    await pumpResearch(t, app);
    expect(app.course.topics.length, 3);
    final rs = app.course.researches;
    final students = app.snap.students;
    expect(
        rs.length,
        Calc.teamsOf(students.where((x) => x.group == 'فوج 1').toList()).length +
            Calc.teamsOf(students.where((x) => x.group == 'فوج 2').toList()).length);
    expect(rs.every((r) => r.studentIds.length >= 2), isTrue);
    // One research per team, one topic per team in order.
    final want = ['المنهج التجريبي', 'المنهج الوصفي', 'دراسة حالة'];
    for (final g in ['فوج 1', 'فوج 2']) {
      final teams = Calc.teamsOf(students.where((x) => x.group == g).toList());
      for (var i = 0; i < teams.length; i++) {
        final r = rs.firstWhere((x) => x.studentIds.first == teams[i].first.id);
        expect(r.title, want[i % 3], reason: '$g $i');
        expect(r.group, g);
        expect(r.studentIds.length, teams[i].length, reason: '$g $i');
      }
    }
    // The teacher sees the whole map on the screen.
    expect(find.text('خريطة التوزيع'), findsOneWidget);
    expect(find.textContaining('المنهج التجريبي'), findsWidgets);
    await shot(t, '11d_research_distributed');
    // Re-running keeps graded work and does not duplicate.
    await t.runAsync(() async {
      final first = app.course.researches.first;
      await app.store.saveCourse(app.course.copyWith(researches: [
        for (final r in app.course.researches)
          r.id == first.id ? r.copyWith(mark: 4.0, status: ResStatus.graded) : r
      ]));
      await Future<void>.delayed(const Duration(milliseconds: 10));
    });
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('act-distribute')));
    await t.pumpAndSettle();
    await t.tap(find.text('وزّع'));
    await settle(t);
    expect(app.course.researches.where((r) => r.mark == 4.0).length, 1);
    await shot(t, '11d_research_distributed');

    // Notice: per group. Portal records only show the title once sent.
    expect(app.course.researches.any((r) => r.notified), isFalse);
    await t.tap(find.byKey(const ValueKey('act-notify')));
    await t.pumpAndSettle();
    await shot(t, '11e_research_notify_sheet');
    await t.tap(find.byKey(const ValueKey('notify-فوج 1')));
    await settle(t);
    expect(app.course.researches.where((r) => r.group == 'فوج 1').every((r) => r.notified), isTrue);
    expect(app.course.researches.where((r) => r.group == 'فوج 2').any((r) => r.notified), isFalse);
    final s1 = students.firstWhere((x) => x.group == 'فوج 1');
    final s2 = students.where((x) => x.group == 'فوج 2').toList()[1];
    expect(portalRecord(app.snap, s1)['researchInfo'], isNotNull);
    expect(portalRecord(app.snap, s2)['researchInfo'], isNull);
    expect(portalRecord(app.snap, s1)['researchInfo']['notified'], isTrue);
  });

  testWidgets('student portal shows the research card', (t) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    final app = (await t.runAsync(seeded))!;
    final st = app.snap.students[0];
    await t.runAsync(() async {
      final mate = app.snap.students[1];
      await app.store.saveCourse(app.snap.course.copyWith(researches: [
        Research(
          id: 'r1',
          title: 'المنهج التجريبي في التعليم',
          group: 'فوج 1',
          studentIds: [st.id, mate.id],
          due: '2026-12-20',
          status: ResStatus.graded,
          mark: 4.5,
          notified: true,
        ),
      ]));
      await Future<void>.delayed(const Duration(milliseconds: 10));
    });
    final rec = portalRecord(app.snap, st);
    final data = PortalData(
        course: 'منهجية البحث العلمي',
        announcements: app.snap.course.announcements,
        record: rec);
    await t.pumpWidget(host(StudentPortalScreen(source: _Fake(data))));
    await t.enterText(find.byType(TextField).at(0), 'k7m2xq4p');
    await t.enterText(find.byType(TextField).at(1), st.regNo);
    await t.tap(find.text('عرض نتائجي'));
    await t.pumpAndSettle();
    expect(find.text('المنهج التجريبي في التعليم'), findsOneWidget);
    expect(find.textContaining('4.50 من 6'), findsOneWidget);
    expect(find.text('أدخل لك الأستاذ علامة بحثك'), findsOneWidget);
    await shot(t, '11c_portal_research');
  });

  testWidgets('professor intro: teacher edits it, student sees it', (t) async {
    t.view.physicalSize = const Size(1080, 6000);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    final app = (await t.runAsync(seeded))!;
    await t.pumpWidget(host(ChangeNotifierProvider.value(value: app, child: const CourseEditor())));
    await t.pump();
    await t.ensureVisible(find.byKey(const ValueKey('prof-name')));
    await t.enterText(find.byKey(const ValueKey('prof-name')), 'د. محمد');
    await t.enterText(find.byKey(const ValueKey('prof-title')), 'أستاذ محاضر');
    await t.enterText(find.byKey(const ValueKey('prof-bio')), 'أستاذ محاضر في المنهجية');
    await t.ensureVisible(find.text('حفظ'));
    await t.tap(find.text('حفظ'));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await t.pump();
    expect(app.course.profName, 'د. محمد');
    expect(Course.fromMap(app.course.toMap()).profBio, 'أستاذ محاضر في المنهجية');
    final st = app.snap.students[0];
    final rec = portalRecord(app.snap, st);
    expect((rec['prof'] as Map)['name'], 'د. محمد');
    expect((rec['prof'] as Map)['title'], 'أستاذ محاضر');
    final data = PortalData(course: 'x', announcements: const [], record: rec);
    await t.pumpWidget(const SizedBox());
    await t.pumpAndSettle();
    await t.pumpWidget(host(StudentPortalScreen(source: _Fake(data))));
    await t.pump();
    await t.enterText(find.byType(TextField).at(0), 'k7m2xq4p');
    await t.enterText(find.byType(TextField).at(1), st.regNo);
    await t.ensureVisible(find.text('عرض نتائجي'));
    await t.tap(find.text('عرض نتائجي'));
    await t.pumpAndSettle();
    expect(find.text('عن الأستاذ', skipOffstage: false), findsOneWidget);
    expect(find.text('أستاذ محاضر في المنهجية', skipOffstage: false), findsOneWidget);
  });

  testWidgets('professor intro is published to students on save', (t) async {
    t.view.physicalSize = const Size(1080, 6000);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    final app = (await t.runAsync(seeded))!;
    await t.runAsync(() => app.store.saveCourse(app.course.copyWith(portalCode: 'abcd1234')));
    await t.pumpWidget(host(ChangeNotifierProvider.value(value: app, child: const CourseEditor())));
    await t.pump();
    await t.enterText(find.byKey(const ValueKey('prof-name')), 'د. محمد');
    await t.tap(find.text('حفظ'));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await t.pump();
    expect((app.store as MemoryStore).synced.length, app.snap.students.where((s) => s.regKey.isNotEmpty).length);
    expect(find.text('وصل التعريف بالأستاذ إلى الطلبة'), findsOneWidget);
  });

}

class _Fake extends PortalSource {
  final PortalData d;
  _Fake(this.d);
  @override
  Future<PortalData?> fetch(String code, String regNo) async => d;
}


void emptyCatalogTests() {
  testWidgets('student sign-up asks for the tree, never for free text', (t) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    await t.pumpWidget(host(AuthScreen(service: FirebaseAuthService(catalogLoader: () async => const []))));
    await t.tap(find.text('إنشاء حساب جديد'));
    await t.pump();
    await t.tap(find.text('طالب'));
    await t.pump();
    expect(find.textContaining('لا توجد مقاييس منشورة'), findsNothing);
    for (final l in ['التخصص', 'السنة', 'الفوج']) {
      expect(find.widgetWithText(TextField, l), findsNothing);
    }
    expect(find.textContaining('هيكل الجامعة'), findsWidgets);
  });
}


void cardShotTests() {
  testWidgets('student cards and teacher requests render', (t) async {
    t.view.physicalSize = const Size(1080, 2500);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    CatalogEntry e(String i, String m) => CatalogEntry(id: i, module: m, specialty: 'علم الاجتماع', year: 'ليسانس 2', groups: const ['فوج 1'], code: 'c$i');
    await t.pumpWidget(host(StudentHome(
      source: _CardsFake([
        ModuleCard(e('1', 'منهجية البحث العلمي'), CardState.none),
        ModuleCard(e('2', 'علم النفس العام'), CardState.pending),
        ModuleCard(e('3', 'الإحصاء'), CardState.approved),
      ]),
      account: const Account(role: 'student', first: 'سارة', last: 'حداد', bac: '2024001', specialty: 'علم الاجتماع', year: 'ليسانس 2', group: 'فوج 1'),
    )));
    await t.pump();
    await t.pump();
    await shot(t, '20_student_cards');
    final store = MemoryStore(Snapshot(
      course: const Course(portalCode: 'abc12345'),
      students: const [Student(id: 's1', regNo: '2024001', firstName: 'سارة', lastName: 'حداد', group: 'فوج 1')],
      sessions: const [], attendance: const {}, grades: const {},
    ));
    store.requests.addAll(const [JoinRequest(uid: 'u1', bac: '2024001', name: 'سارة حداد'), JoinRequest(uid: 'u2', bac: '9999999', name: 'غريب')]);
    final app = AppState(store);
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await t.pumpWidget(host(ChangeNotifierProvider.value(value: app, child: const RequestsScreen())));
    await t.pump();
    await t.pump();
    await shot(t, '21_requests');
  });

  testWidgets('a join request shows the group the student chose', (t) async {
    t.view.physicalSize = const Size(1080, 2500);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    final store = MemoryStore(Snapshot(
      course: const Course(portalCode: 'abc12345'),
      students: const [Student(id: 's1', regNo: '2024001', firstName: 'سارة', lastName: 'حداد', group: 'فوج 1')],
      sessions: const [], attendance: const {}, grades: const {},
    ));
    store.requests.addAll(const [
      JoinRequest(uid: 'u1', bac: '2024001', name: 'سارة حداد', group: 'فوج 2', first: 'سارة', last: 'حداد'),
      JoinRequest(uid: 'u3', bac: '2023333', name: 'أمين بن علي', group: '', first: 'أمين', last: 'بن علي'),
    ]);
    final app = AppState(store);
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await t.pumpWidget(host(ChangeNotifierProvider.value(value: app, child: const RequestsScreen())));
    await t.pump();
    await t.pump();
    await shot(t, 'rq1_request_group');
  });
}


class _CardsFake extends PortalSource {
  final List<ModuleCard> l;
  _CardsFake(this.l);
  @override
  Future<PortalData?> fetch(String code, String regNo) async => null;
  @override
  Future<List<ModuleCard>> cards(Account a) async => l;
}
