import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rafiq_app/auth_service.dart';
import 'package:rafiq_app/chat.dart';
import 'package:rafiq_app/models.dart';
import 'package:rafiq_app/qr.dart';
import 'package:rafiq_app/screens/chat_screens.dart';
import 'package:rafiq_app/screens/more.dart';
import 'package:rafiq_app/screens/dashboard.dart';
import 'package:rafiq_app/screens/students.dart';
import 'package:rafiq_app/screens/attendance.dart';
import 'package:rafiq_app/screens/portal.dart';
import 'package:rafiq_app/screens/qr_screens.dart';
import 'package:rafiq_app/store.dart';
import 'package:rafiq_app/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'screens_test.dart' show host, shot, loadFonts, seeded;

class _S extends PortalSource {
  PortalData? d;
  @override
  Future<PortalData?> fetch(String code, String regNo) async => d;
  @override
  Future<List<ModuleCard>> cards(Account a) async => [];
}

Future<void> settle(WidgetTester t) async {
  await t.pump(const Duration(milliseconds: 600));
  await t.pump(const Duration(milliseconds: 600));
}

void main() {
  setUpAll(loadFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    darkMode.value = false;
  });

  test('qr payload round trip and rejects junk', () {
    final p = parseQr(qrPayload('c1', 's9', 'tok'))!;
    expect([p.code, p.sid, p.token], ['c1', 's9', 'tok']);
    expect(parseQr('hello'), isNull);
    expect(parseQr('RFQ1|a|b'), isNull);
    expect(parseQr('X|a|b|c'), isNull);
    expect(newQrToken().length, 16);
    expect(newQrToken(), isNot(newQrToken()));
  });

  test('memory qr: only the current or previous code works', () async {
    final q = MemoryQr();
    await q.publish('c', 's1', 't2', 't1');
    await q.checkIn('c', 'r1', 'u', 's1', 't1');
    await q.checkIn('c', 'r2', 'u', 's1', 't2');
    expect(q.regs, ['r1', 'r2']);
    expect(() => q.checkIn('c', 'r3', 'u', 's1', 'old'), throwsA(isA<CheckInDenied>()));
    expect(() => q.checkIn('c', 'r3', 'u', 's2', 't2'), throwsA(isA<CheckInDenied>()));
    await q.clear('c');
    expect(() => q.checkIn('c', 'r3', 'u', 's1', 't2'), throwsA(isA<CheckInDenied>()));
  });

  testWidgets('chat: student writes, teacher sees it in the inbox and replies', (t) async {
    t.view.physicalSize = const Size(1080, 2200);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    final mem = MemoryChat();
    chatSource = mem;
    final now = DateTime.now().millisecondsSinceEpoch;
    mem.seed('c1', 'r1', 'أمينة بن عيسى', [
      ChatMsg(from: 's', text: 'السلام عليكم أستاذ، متى آخر أجل لتسليم البحث؟', at: now - 7200000),
      ChatMsg(from: 't', text: 'وعليكم السلام، قبل نهاية الشهر إن شاء الله.', at: now - 3600000),
    ]);
    await t.pumpWidget(host(const ChatScreen(code: 'c1', reg: 'r1', title: 'الأستاذ', studentName: 'أمينة بن عيسى', asTeacher: false)));
    await settle(t);
    expect(find.textContaining('آخر أجل'), findsOneWidget);
    await shot(t, 'f_chat_student');
    await t.enterText(find.byKey(const ValueKey('chat-input')), 'شكراً أستاذ');
    await t.tap(find.byKey(const ValueKey('chat-send')));
    await settle(t);
    expect(find.text('شكراً أستاذ'), findsOneWidget);
    expect((await mem.thread('c1', 'r1'))!.lastFrom, 's');
    // empty message is not sent
    await t.tap(find.byKey(const ValueKey('chat-send')));
    await settle(t);
    expect((await mem.thread('c1', 'r1'))!.lastText, 'شكراً أستاذ');

    final app = (await t.runAsync(seeded))!;
    final st = app.snap.students[0];
    mem.seed('k7m2xq4p', st.regNo.trim(), st.fullName, await mem.messages('c1', 'r1').first);
    await t.pumpWidget(host(ChangeNotifierProvider.value(value: app, child: const TeacherInbox())));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await settle(t);
    expect(find.byKey(ValueKey('thread-${st.regNo.trim()}')), findsOneWidget);
    await shot(t, 'f_inbox');
    await t.tap(find.byKey(ValueKey('thread-${st.regNo.trim()}')));
    await settle(t);
    await t.enterText(find.byKey(const ValueKey('chat-input')), 'العفو');
    await t.tap(find.byKey(const ValueKey('chat-send')));
    await settle(t);
    expect((await mem.thread('k7m2xq4p', st.regNo.trim()))!.lastFrom, 't');
    await shot(t, 'f_chat_teacher');
  });

  testWidgets('qr session: marks unmarked absent, check-ins become present, rotates, clears', (t) async {
    t.view.physicalSize = const Size(1080, 2200);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    final mem = MemoryQr();
    qrBackend = mem;
    final app = (await t.runAsync(seeded))!;
    final s = app.snap;
    final ses = s.sessions.first;
    final st0 = s.students[0], st1 = s.students[1];
    await t.pumpWidget(host(ChangeNotifierProvider.value(value: app, child: QrSessionScreen(session: ses))));
    await t.pump(const Duration(milliseconds: 100));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await settle(t);
    expect(mem.sid, ses.id);
    final first = mem.token!;
    // everyone not marked is now absent until they scan
    expect(app.snap.attendance[st1.id]?[ses.id], AttStatus.absent);
    await shot(t, 'f_qr_teacher');
    await mem.checkIn('k7m2xq4p', st0.regNo, 'u', ses.id, first);
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await settle(t);
    expect(find.textContaining('حضر 1 من'), findsOneWidget);
    expect(app.snap.attendance[st0.id]?[ses.id], AttStatus.present);
    // 30 seconds later the code is new and the old one still works once
    for (var i = 0; i < 31; i++) {
      await t.pump(const Duration(seconds: 1));
    }
    expect(mem.token, isNot(first));
    expect(mem.prev, first);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
    expect(mem.token, isNull);
  });

  testWidgets('scan: success, wrong module, junk, denied', (t) async {
    t.view.physicalSize = const Size(1080, 2200);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    final mem = MemoryQr();
    qrBackend = mem;
    await mem.publish('c1', 's1', 'tok', '-');
    late void Function(String) go;
    scannerBuilder = (onCode) {
      go = onCode;
      return Container(color: const Color(0xFF222222), alignment: Alignment.center, child: const Text('الكاميرا', style: TextStyle(color: Colors.white)));
    };
    await t.pumpWidget(host(const ScanScreen(code: 'c1', reg: 'r1', uid: 'u1')));
    await settle(t);
    await shot(t, 'f_scan');
    go('hello');
    await settle(t);
    expect(find.textContaining('ليس رمز'), findsOneWidget);
    go(qrPayload('other', 's1', 'tok'));
    await settle(t);
    expect(find.textContaining('مقياس آخر'), findsOneWidget);
    go(qrPayload('c1', 's1', 'stale'));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await settle(t);
    expect(mem.regs, isEmpty);
    expect(find.byKey(const ValueKey('scan-ok')), findsNothing);
    go(qrPayload('c1', 's1', 'tok'));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await settle(t);
    expect(mem.regs, ['r1']);
    expect(find.byKey(const ValueKey('scan-ok')), findsOneWidget);
    await shot(t, 'f_scan_ok');
  });

  testWidgets('dark mode: switch flips the notifier and persists', (t) async {
    t.view.physicalSize = const Size(1080, 3000);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    final app = (await t.runAsync(seeded))!;
    await t.pumpWidget(host(ChangeNotifierProvider.value(value: app, child: SettingsScreen(onSignOut: () async {}))));
    await settle(t);
    await shot(t, 'f_settings_light');
    await t.ensureVisible(find.byKey(const ValueKey('dark-switch')));
    await t.tap(find.byKey(const ValueKey('dark-switch')));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await settle(t);
    expect(darkMode.value, isTrue);
    expect((await t.runAsync(() async => (await SharedPreferences.getInstance()).getKeys().isNotEmpty)), isTrue);
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(host(ChangeNotifierProvider.value(value: app, child: SettingsScreen(onSignOut: () async {}))));
    await settle(t);
    await shot(t, 'f_settings_dark');
    for (final e in {'f_dark_dashboard': const Scaffold(body: DashboardScreen()), 'f_dark_students': const StudentsScreen(), 'f_dark_attendance': const AttendanceScreen()}.entries) {
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(host(ChangeNotifierProvider.value(value: app, child: e.value)));
      await settle(t);
      await shot(t, e.key);
    }
    expect(AppColors.bg, isNot(const Color(0xFFFFFFFF)));
    await t.runAsync(() => setDarkMode(false));
    expect(darkMode.value, isFalse);
  });

  testWidgets('student module page shows ask and scan buttons', (t) async {
    t.view.physicalSize = const Size(1080, 2600);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    chatSource = MemoryChat();
    final app = (await t.runAsync(seeded))!;
    final rec = portalRecord(app.snap, app.snap.students[0]);
    final s = _S()..d = PortalData(course: 'مدخل الى علم المكتبات', announcements: const [], record: rec);
    await t.pumpWidget(host(StudentPortalScreen(source: s, regNo: app.snap.students[0].regNo, code: 'c1')));
    await settle(t);
    await t.ensureVisible(find.byKey(const ValueKey('ask-teacher')));
    expect(find.byKey(const ValueKey('scan-qr')), findsOneWidget);
    await shot(t, 'f_portal_light');
    await t.runAsync(() => setDarkMode(true));
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(host(StudentPortalScreen(source: s, regNo: app.snap.students[0].regNo, code: 'c1')));
    await settle(t);
    await shot(t, 'f_portal_dark');
    await t.runAsync(() => setDarkMode(false));
  });
}
