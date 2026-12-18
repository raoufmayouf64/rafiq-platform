import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:rafiq_app/app_state.dart';
import 'package:rafiq_app/models.dart';
import 'package:rafiq_app/screens/portal.dart';
import 'package:rafiq_app/screens/submissions.dart';
import 'package:rafiq_app/store.dart';
import 'package:rafiq_app/theme.dart';

final key = GlobalKey();
Widget host(Widget child) => RepaintBoundary(
    key: key,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      locale: const Locale('ar'),
      builder: (_, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      home: child,
    ));

/// Waits until the store has delivered its first snapshot, instead of sleeping
/// a fixed 20 ms and hoping the runner was fast enough.
Future<void> waitLoaded(WidgetTester t, AppState app) async {
  await t.runAsync(() async {
    for (var i = 0; i < 400 && app.loading; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
  });
}

Future<void> shot(WidgetTester t, String n) async {
  final dir = Platform.environment['SHOTS'];
  if (dir == null) return;
  await t.runAsync(() async {
    final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 2);
    final d = await img.toByteData(format: ui.ImageByteFormat.png);
    File('$dir/$n.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(d!.buffer.asUint8List());
  });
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

  final info = {'notified': true, 'title': 'المنهج التجريبي في التعليم', 'due': '2026-12-20', 'status': 'inProgress', 'mark': null};
  final sub = Submission(name: 'بحث_المنهج_التجريبي.pdf', bytes: 3400000, at: DateTime(2026, 12, 7));
  final today = DateTime(2026, 12, 7);

  testWidgets('student card: empty, uploading, submitted, graded', (t) async {
    t.view.physicalSize = const Size(1080, 2600);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    var picked = 0;
    await t.pumpWidget(host(Scaffold(
      backgroundColor: const Color(0xFFF6F9FB),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(14),
        child: Column(children: [
          StudentResearchCard(info: info, today: today, onPick: () => picked++),
          StudentResearchCard(info: info, today: today, uploading: true),
          StudentResearchCard(info: {...info, 'status': 'submitted'}, today: today, submission: sub, onPick: () => picked++),
          StudentResearchCard(info: {...info, 'status': 'graded', 'mark': 4.5}, today: today, submission: sub, onPick: () => picked++),
        ]),
      ),
    )));
    await t.pump();
    expect(find.text('أرسل لك الأستاذ عنوان بحثك'), findsNWidgets(3));
    expect(find.text('باقي 13 يوم'), findsNWidgets(3));
    expect(find.text('رفع البحث (PDF)'), findsNWidgets(2));
    expect(find.text('استبدال الملف'), findsOneWidget); // graded one cannot be replaced
    expect(find.text('تم التسليم ✓'), findsNWidgets(2));
    expect(find.textContaining('لا يمكن استبدال'), findsOneWidget);
    await t.tap(find.text('رفع البحث (PDF)').first);
    expect(picked, 1);
    await shot(t, '50_student_F');
  });

  testWidgets('teacher tabs: who submitted, who has not, open file', (t) async {
    t.view.physicalSize = const Size(1080, 1800);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    final store = MemoryStore(Snapshot(
      course: const Course(portalCode: 'abc12345'),
      students: const [
        Student(id: 's1', regNo: '2024001', firstName: 'أمين', lastName: 'بن عيسى', group: 'فوج 1'),
        Student(id: 's2', regNo: '2024002', firstName: 'سارة', lastName: 'حداد', group: 'فوج 1'),
        Student(id: 's3', regNo: '2024003', firstName: 'يوسف', lastName: 'مرابط', group: 'فوج 1'),
      ],
      sessions: const [],
      attendance: const {},
      grades: const {},
    ));
    store.submissionsByReg['2024001'] = sub;
    store.submissionsByReg['2024002'] = Submission(name: 'sara.pdf', bytes: 900000, at: DateTime(2026, 12, 6));
    final app = AppState(store);
    await waitLoaded(t, app);
    final opened = <String>[];
    await t.pumpWidget(host(ChangeNotifierProvider.value(
        value: app, child: SubmissionsScreen(opener: (c, r) async => opened.add('$c/$r')))));
    await t.pump();
    await waitLoaded(t, app);
    await t.pump();
    expect(find.text('سلّموا (2)'), findsOneWidget);
    expect(find.text('لم يسلّموا (1)'), findsOneWidget);
    await shot(t, '51_teacher_F');
    await t.tap(find.byKey(const ValueKey('sub-s1')));
    await t.pump();
    expect(opened, ['abc12345/2024001']);
    await t.tap(find.byKey(const ValueKey('tab-todo')));
    await t.pump();
    expect(find.text('مرابط يوسف'), findsOneWidget);
    expect(find.text('بن عيسى أمين'), findsNothing);
  });
}
