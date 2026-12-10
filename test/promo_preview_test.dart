import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rafiq_app/app_state.dart';
import 'package:rafiq_app/auth_service.dart' show Account;
import 'package:rafiq_app/chat.dart';
import 'package:rafiq_app/models.dart';
import 'package:rafiq_app/qr.dart';
import 'package:rafiq_app/screens/chat_screens.dart';
import 'package:rafiq_app/screens/portal.dart';
import 'package:rafiq_app/screens/qr_screens.dart';
import 'package:rafiq_app/screens/requests.dart';
import 'package:rafiq_app/store.dart';
import 'package:rafiq_app/theme.dart';

final key = GlobalKey();

Future<void> loadFonts() async {
  final l = FontLoader('Tajawal');
  for (final f in ['Regular', 'Medium', 'Bold']) {
    l.addFont(rootBundle.load('assets/fonts/Tajawal-$f.ttf'));
  }
  await l.load();
  final ic = FontLoader('MaterialIcons')..addFont(File('test/fonts/MaterialIcons-Regular.otf').readAsBytes().then((b) => ByteData.view(b.buffer)));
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
  await t.runAsync(() async {
    final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 1.6);
    final d = await img.toByteData(format: ui.ImageByteFormat.png);
    File('/tmp/shots/$name.png').writeAsBytesSync(d!.buffer.asUint8List());
  });
}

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
  setUpAll(loadFonts);
  const size = Size(786, 1700);

  void view(WidgetTester t) {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
  }

  testWidgets('p2_requests', (t) async {
    view(t);
    final store = MemoryStore(Snapshot(
      course: const Course(portalCode: 'abc12345', specialty: 'علوم إنسانية واجتماعية', level: 'ليسانس 1'),
      students: const [Student(id: 's1', regNo: '2024001', firstName: 'سارة', lastName: 'حداد', group: 'فوج 1')],
    ));
    store.requests.addAll(const [
      JoinRequest(uid: 'u1', bac: '2024001', name: 'سارة حداد', group: 'فوج 1', specialty: 'علوم إنسانية واجتماعية', year: 'ليسانس 1', first: 'سارة', last: 'حداد'),
      JoinRequest(uid: 'u2', bac: '2024005', name: 'أمين بن علي', group: 'فوج 2', first: 'أمين', last: 'بن علي'),
      JoinRequest(uid: 'u3', bac: '2024006', name: 'ليلى مراد', group: 'فوج 3', first: 'ليلى', last: 'مراد'),
    ]);
    final app = AppState(store);
    await t.pumpWidget(host(ChangeNotifierProvider.value(value: app, child: const RequestsScreen())));
    await t.pump();
    await t.pump();
    await shot(t, 'p2_requests');
  });

  testWidgets('p3_research', (t) async {
    view(t);
    await t.pumpWidget(host(Scaffold(
      backgroundColor: AppColors.bg,
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 60, 16, 16), children: const [
        StudentResearchCard(info: {'title': 'من الوثيقة إلى المعلمة الرقمية', 'due': '2026-12-24', 'notified': true}),
      ]),
    )));
    await t.pump();
    await shot(t, 'p3_research');
  });

  testWidgets('p4_qr', (t) async {
    view(t);
    qrBackend = MemoryQr();
    final store = MemoryStore(Snapshot(
      course: const Course(portalCode: 'abc12345', specialty: 'علوم إنسانية واجتماعية', level: 'ليسانس 1'),
      students: const [
        Student(id: 's1', regNo: '2024001', firstName: 'سارة', lastName: 'حداد', group: 'فوج 1'),
        Student(id: 's2', regNo: '2024002', firstName: 'أمين', lastName: 'بن علي', group: 'فوج 1'),
        Student(id: 's3', regNo: '2024003', firstName: 'ليلى', lastName: 'مراد', group: 'فوج 1'),
      ],
      sessions: const [Session(id: 'ses1', number: 6, date: '2026-12-09')],
    ));
    final app = AppState(store);
    await t.pumpWidget(host(ChangeNotifierProvider.value(value: app, child: const QrSessionScreen(session: Session(id: 'ses1', number: 6, date: '2026-12-09')))));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    await shot(t, 'p4_qr');
  });

  testWidgets('p5_chat', (t) async {
    view(t);
    SharedPreferences.setMockInitialValues({});
    final mc = MemoryChat();
    mc.seed('AB12CD34', '2024001', 'سارة حداد', [
      ChatMsg(from: 's', text: 'السلام عليكم أستاذة، ممكن توضيح حول محاور البحث؟', at: DateTime.now().millisecondsSinceEpoch - 3600000),
      ChatMsg(from: 't', text: 'وعليكم السلام سارة، المحاور موجودة في الوثيقة المرفقة في صفحة المقياس', at: DateTime.now().millisecondsSinceEpoch - 3000000),
      ChatMsg(from: 's', text: 'شكراً، وهل التسليم قبل نهاية الشهر؟', at: DateTime.now().millisecondsSinceEpoch - 2400000),
      ChatMsg(from: 't', text: 'نعم، آخر أجل هو 24 ديسمبر. بالتوفيق', at: DateTime.now().millisecondsSinceEpoch - 1800000),
    ]);
    chatSource = mc;
    await t.pumpWidget(host(const ChatScreen(code: 'AB12CD34', reg: '2024001', title: 'مدخل إلى علم المكتبات', studentName: 'سارة حداد', asTeacher: true)));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    await shot(t, 'p5_chat');
  });

  testWidgets('p6_dark', (t) async {
    view(t);
    SharedPreferences.setMockInitialValues({});
    darkMode.value = true;
    addTearDown(() => darkMode.value = false);
    const acc = Account(role: 'student', first: 'رؤوف', last: 'معيوف', bac: '20230001', specialty: 'علوم إنسانية واجتماعية', year: 'ليسانس 1', group: '01');
    await t.pumpWidget(host(StudentHome(source: FakeSource(), account: acc)));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    await shot(t, 'p6_dark_home');
  });
}
