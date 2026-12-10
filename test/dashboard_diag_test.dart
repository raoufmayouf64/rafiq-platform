import 'dart:io';
import 'dart:ui' as ui;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:rafiq_app/app_state.dart';
import 'package:rafiq_app/models.dart';
import 'package:rafiq_app/screens/dashboard.dart';
import 'package:rafiq_app/screens/shell.dart';
import 'package:rafiq_app/store.dart';
import 'package:rafiq_app/theme.dart';

final key = GlobalKey();

Snapshot snap() {
  const course = Course(name: 'منهجية البحث العلمي', level: 'ليسانس 2', specialty: 'علوم إنسانية واجتماعية', semester: 'السداسي الثالث', portalCode: 'RCH202');
  final students = <Student>[
    const Student(id: 's1', regNo: '2023110450', firstName: 'أمين', lastName: 'بوقرة', group: 'فوج 1'),
    const Student(id: 's2', regNo: '2023110471', firstName: 'ياسمين', lastName: 'بن عيسى', group: 'فوج 1'),
    const Student(id: 's3', regNo: '2023110488', firstName: 'محمد', lastName: 'زروقي', group: 'فوج 2'),
    const Student(id: 's4', regNo: '2023110502', firstName: 'سارة', lastName: 'حمدي', group: 'فوج 2'),
    const Student(id: 's5', regNo: '2023110519', firstName: 'إلياس', lastName: 'مزيان', group: 'فوج 3'),
    const Student(id: 's6', regNo: '2023110530', firstName: 'نور الهدى', lastName: 'عمراني', group: 'فوج 3'),
  ];
  final sessions = <Session>[
    const Session(id: 'x1', number: 1, date: '2026-10-07'),
    const Session(id: 'x2', number: 2, date: '2026-10-14'),
    const Session(id: 'x3', number: 3, date: '2026-10-21'),
    const Session(id: 'x4', number: 4, date: '2026-10-28'),
    const Session(id: 'x5', number: 5, date: '2026-11-04'),
  ];
  final attendance = <String, Map<String, AttStatus>>{
    for (final s in students)
      s.id: {for (final x in sessions) x.id: AttStatus.present},
  };
  final grades = <String, ManualGrades>{
    for (final s in students) s.id: const ManualGrades(research: 15, exam1: 14, exam2: 13, participation: 16),
  };
  return Snapshot(course: course, students: students, sessions: sessions, attendance: attendance, grades: grades);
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

  Future<void> capture(WidgetTester t, String name) async {
    await t.runAsync(() async {
      await precacheImage(const AssetImage('assets/logo.png'), t.element(find.byType(MaterialApp)));
    });
    await t.pumpAndSettle();
    final chart = find.byType(BarChart, skipOffstage: false);
    if (chart.evaluate().isNotEmpty) {
      final box = t.renderObject<RenderBox>(chart.first);
      final panel = box.parent;
      // ignore: avoid_print
      print('CHART rect=${t.getRect(chart.first)} size=${box.size}');
      // ignore: avoid_print
      print('CHART transform to root=${box.getTransformTo(null)}');
      var p = panel;
      var depth = 0;
      while (p != null && depth < 6) {
        if (p is RenderBox) {
          // ignore: avoid_print
          print('  ancestor[$depth] ${p.runtimeType} size=${p.size} origin=${p.localToGlobal(Offset.zero)}');
        }
        p = p.parent;
        depth++;
      }
    }
    await t.runAsync(() async {
      final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 3);
      final d = await img.toByteData(format: ui.ImageByteFormat.png);
      Directory('/downloads/promo').createSync(recursive: true);
      File('/downloads/promo/$name.png').writeAsBytesSync(d!.buffer.asUint8List());
    });
  }

  testWidgets('diag_a_plain', (t) async {
    t.view.physicalSize = const Size(1170, 2532);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final st = AppState(MemoryStore(snap()));
    await t.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        locale: const Locale('ar'),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: ChangeNotifierProvider<AppState>.value(
            value: st,
            child: const Scaffold(body: DashboardScreen()),
          ),
        ),
      ),
    ));
    await capture(t, 'diag_a_plain');
  });

  testWidgets('diag_b_shell', (t) async {
    t.view.physicalSize = const Size(1170, 2532);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final st = AppState(MemoryStore(snap()));
    await t.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        locale: const Locale('ar'),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: ChangeNotifierProvider<AppState>.value(
            value: st,
            child: const TeacherShell(email: 'r.maayouf@univ-msila.dz'),
          ),
        ),
      ),
    ));
    await capture(t, 'diag_b_shell');
  });
}
