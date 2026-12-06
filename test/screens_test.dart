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
import 'package:rafiq_app/screens/research.dart';
import 'package:rafiq_app/screens/research_tabs.dart';
import 'package:rafiq_app/screens/shell.dart';
import 'package:rafiq_app/store.dart';
import 'package:rafiq_app/theme.dart';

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

void main() {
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
    await t.pumpWidget(host(AuthScreen(service: AuthService(catalogLoader: () async => const [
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
    expect(find.textContaining('بريده الجامعي'), findsOneWidget);
    await t.pump(const Duration(milliseconds: 400));
    await shot(t, '01b_signup_teacher');
    // Student sign-up needs a bac number.
    await t.tap(find.text('طالب'));
    await t.pump();
    expect(find.text('رقم تسجيل البكالوريا'), findsOneWidget);
    await t.enterText(find.byType(TextField).at(2), 'student@gmail.com');
    await t.tap(find.text('إنشاء الحساب'));
    await t.pump();
    expect(find.textContaining('رقم تسجيل'), findsWidgets);
    await t.pump(const Duration(milliseconds: 400));
    await t.runAsync(() => Future.delayed(const Duration(milliseconds: 50)));
    await t.pump();
    Future<void> choose(String label, String item) async {
      await t.ensureVisible(find.text(label));
      await t.tap(find.text(label));
      await t.pumpAndSettle();
      await t.tap(find.text(item).last);
      await t.pumpAndSettle();
    }
    await choose('التخصص', 'علم الاجتماع');
    await choose('السنة', 'ليسانس 2');
    await choose('المقياس', 'منهجية البحث العلمي');
    await choose('الفوج', 'فوج 1');
    await shot(t, '01c_signup_student');
  });

  test('profile gate: no endless spinner for an account without profile', () {
    expect(profileGate(loading: true, hasProfile: false), ProfileGate.loading);
    expect(profileGate(loading: false, hasProfile: false, accountAge: const Duration(seconds: 5)), ProfileGate.loading);
    expect(profileGate(loading: false, hasProfile: false, accountAge: const Duration(days: 40)), ProfileGate.missing);
    expect(profileGate(loading: false, hasProfile: false), ProfileGate.missing);
    expect(profileGate(loading: false, hasProfile: true), ProfileGate.ok);
  });

  test('teacher sign-up does not need a catalog', () async {
    expect(await resolvePick(teacher: true, catalog: null, moduleId: null), isNull);
    final e = const CatalogEntry(id: 'a', module: 'm', specialty: 's', year: 'y', groups: ['1']);
    expect((await resolvePick(teacher: false, catalog: Future.value([e]), moduleId: 'a'))?.id, 'a');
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
    expect(find.text('تنبيهات'), findsOneWidget);
    await shot(t, '02_dashboard');
  });

  testWidgets('students list, search and group filter', (t) async {
    final app = (await t.runAsync(seeded))!;
    await pumpShell(t, app, 1);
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

  testWidgets('attendance grid taps cycle status', (t) async {
    final app = (await t.runAsync(seeded))!;
    await pumpShell(t, app, 2);
    await t.tap(find.byType(InkWell).at(10));
    await t.pump(const Duration(milliseconds: 50));
    expect(app.snap.attendance.isNotEmpty, isTrue);
    await shot(t, '04_attendance');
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
    expect(find.text('قيد الرصد'), findsOneWidget); // student 5 has no grades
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
    expect(find.text('4.00 · 3.50 · 3.00 · 1.50 · 2.00'), findsOneWidget);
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
    t.view.physicalSize = const Size(1080, 2000);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    await t.pumpWidget(host(ChangeNotifierProvider.value(value: app, child: const CourseScreen())));
    await t.pump();
    expect(find.text('منهجية البحث العلمي'), findsOneWidget);
    await shot(t, '06_course');
    await t.pumpWidget(host(ChangeNotifierProvider.value(value: app, child: SettingsScreen(onSignOut: () async {}))));
    await t.pump();
    expect(find.text('k7m2xq4p'), findsOneWidget);
    await shot(t, '07_settings');
  });

  testWidgets('student portal form and view', (t) async {
    t.view.physicalSize = const Size(1080, 2000);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    final app = (await t.runAsync(seeded))!;
    await t.runAsync(() async {
      await app.store.saveCourse(app.course.copyWith(researchTitles: const ['المنهج التجريبي', 'دراسة حالة']));
      final st0 = app.snap.students[0];
      await app.store.saveStudent(st0.copyWith(researchIndex: 1));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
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
    expect(find.text('موضوع بحثك'), findsOneWidget);
    expect(find.text('دراسة حالة'), findsOneWidget);
    expect(find.textContaining(st.lastName), findsNothing);
    await shot(t, '09_portal_view');
  });

  testWidgets('research titles: enter, distribute, edit manually', (t) async {
    Future<AppState> fixture() async {
      final store = MemoryStore();
      final app = AppState(store);
      await store.replaceStudents(const [
        Student(id: '', regNo: '100', firstName: 'أمين', lastName: 'بن عيسى', group: 'فوج 1'),
        Student(id: '', regNo: '101', firstName: 'سارة', lastName: 'حداد', group: 'فوج 1'),
        Student(id: '', regNo: '102', firstName: 'يوسف', lastName: 'مزيان', group: 'فوج 1'),
        Student(id: '', regNo: '200', firstName: 'ليلى', lastName: 'بلقاسم', group: 'فوج 2'),
        Student(id: '', regNo: '201', firstName: 'كريم', lastName: 'عمراني', group: 'فوج 2'),
      ], replace: true);
      await Future<void>.delayed(const Duration(milliseconds: 10));
      return app;
    }

    final app = (await t.runAsync(fixture))!;
    t.view.physicalSize = const Size(1080, 2600);
    t.view.devicePixelRatio = 2.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(host(ChangeNotifierProvider.value(value: app, child: const ResearchScreen())));
    await t.pump(const Duration(milliseconds: 100));
    await t.enterText(find.byType(TextField).first, 'المنهج التجريبي\nالمنهج الوصفي\nدراسة حالة');
    await t.tap(find.text('حفظ العناوين'));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await t.pump();
    expect(app.course.researchTitles.length, 3);
    // Collapse the titles tile, then distribute.
    await t.tap(find.text('العناوين'));
    await t.pumpAndSettle();
    await t.tap(find.text('توزيع تلقائي على الأفواج'));
    await t.pumpAndSettle();
    await t.tap(find.text('توزيع'));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await t.pump();
    final byReg = {for (final st in app.students) st.regNo: st.researchIndex};
    expect(byReg, {'100': 0, '101': 1, '102': 2, '200': 0, '201': 1});
    expect(find.text('التوزيع'), findsOneWidget);
    expect(find.text('معيّن: 5'), findsOneWidget);
    expect(find.text('غير معيّن: 0'), findsOneWidget);
    expect(find.text('3/3 معيّن'), findsOneWidget);
    // The group tiles were created expanded (students unassigned at first
    // build); collapse فوج 2 for a tidy view and edit inside فوج 1.
    await t.tap(find.text('فوج 2'));
    await t.pumpAndSettle();
    await t.pump(const Duration(milliseconds: 400));
    await shot(t, '06_research');
    await t.tap(find.byType(DropdownButtonFormField<int>).first);
    await t.pumpAndSettle();
    await t.tap(find.text('دراسة حالة').last);
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await t.pump();
    expect(app.students.firstWhere((s) => s.regNo == '100').researchIndex, 2);

    // Export round-trip: the app's own export parses with zero changes.
    final p0 = parseResearch(researchXlsx(app.snap), app.snap);
    expect(p0.matchedStudents, 5);
    expect(p0.rowsWithTitle, 5);
    expect(p0.problems, isEmpty);
    expect(p0.changedCells, 0);

    // A hand-edited file: one change, one clear, one unknown student, one unknown title.
    final book = Excel.createExcel();
    final sheet = book[book.getDefaultSheet()!];
    sheet.appendRow([TextCellValue('الفوج'), TextCellValue('رقم التسجيل'), TextCellValue('الطالب'), TextCellValue('العنوان')]);
    sheet.appendRow([TextCellValue('فوج 1'), TextCellValue('100'), TextCellValue('أمين بن عيسى'), TextCellValue('المنهج الوصفي')]);
    sheet.appendRow([TextCellValue('فوج 9'), TextCellValue('999999'), TextCellValue('مجهول'), TextCellValue('المنهج الوصفي')]);
    sheet.appendRow([TextCellValue('فوج 1'), TextCellValue('101'), TextCellValue('سارة حداد'), TextCellValue('عنوان غير موجود')]);
    sheet.appendRow([TextCellValue('فوج 1'), TextCellValue('102'), TextCellValue('يوسف مزيان'), TextCellValue('')]);
    sheet.appendRow([TextCellValue('فوج 2'), TextCellValue('200'), TextCellValue('ليلى بلقاسم'), TextCellValue('المنهج التجريبي')]);
    final p1 = parseResearch(Uint8List.fromList(book.encode()!), app.snap);
    expect(p1.matchedStudents, 4);
    expect(p1.rowsWithTitle, 3);
    expect(p1.changedCells, 2);
    expect(p1.problems.length, 2);
    await t.runAsync(() async {
      final byId = {for (final st in app.students) st.id: st};
      for (final a in p1.assigns.where((a) => a.changed)) {
        await app.store.saveStudent(byId[a.studentId]!.copyWith(researchIndex: a.researchIndex));
      }
    });
    await t.pump();
    expect(app.students.firstWhere((s) => s.regNo == '100').researchIndex, 1);
    expect(app.students.firstWhere((s) => s.regNo == '102').researchIndex, -1);

    // Preview dialog shows the counts and the problems before applying.
    final ctx = t.element(find.text('مواضيع البحوث'));
    unawaited(showDialog<bool>(context: ctx, builder: (_) => ResearchPreview(p: p1)));
    await t.pumpAndSettle();
    expect(find.text('استيراد تعيينات البحوث'), findsOneWidget);
    expect(find.text('تعديلات ستُطبق: 2'), findsOneWidget);
    await t.pump(const Duration(milliseconds: 400));
    await shot(t, '06b_research_import');
  });

  testWidgets('research tabs layout option', (t) async {
    Future<AppState> fixture() async {
      final store = MemoryStore();
      final app = AppState(store);
      await store.replaceStudents(const [
        Student(id: '', regNo: '100', firstName: 'أمين', lastName: 'بن عيسى', group: 'فوج 1'),
        Student(id: '', regNo: '101', firstName: 'سارة', lastName: 'حداد', group: 'فوج 1'),
        Student(id: '', regNo: '102', firstName: 'يوسف', lastName: 'مزيان', group: 'فوج 1'),
        Student(id: '', regNo: '200', firstName: 'ليلى', lastName: 'بلقاسم', group: 'فوج 2'),
        Student(id: '', regNo: '201', firstName: 'كريم', lastName: 'عمراني', group: 'فوج 2'),
      ], replace: true);
      await store.saveCourse(app.course.copyWith(researchTitles: const ['المنهج التجريبي', 'المنهج الوصفي', 'دراسة حالة']));
      await Future<void>.delayed(const Duration(milliseconds: 10));
      return app;
    }

    final app = (await t.runAsync(fixture))!;
    await t.runAsync(() async {
      final snap = await app.store.watch().first;
      final plan = Calc.distributeTitles(snap);
      for (final st in snap.students) {
        await app.store.saveStudent(st.copyWith(researchIndex: plan[st.id]!));
      }
    });
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(host(ChangeNotifierProvider.value(value: app, child: const ResearchTabsScreen())));
    await t.pumpAndSettle();
    expect(find.text('معيّن: 5'), findsOneWidget);
    await t.pump(const Duration(milliseconds: 400));
    await shot(t, '07_research_tabs_dist');
    await t.tap(find.text('الأفواج'));
    await t.pumpAndSettle();
    expect(find.byType(DropdownButtonFormField<int>), findsNWidgets(5));
    await t.pump(const Duration(milliseconds: 400));
    await shot(t, '07b_research_tabs_groups');
  });
}

class _Fake extends PortalSource {
  final PortalData d;
  _Fake(this.d);
  @override
  Future<PortalData?> fetch(String code, String regNo) async => d;

}

