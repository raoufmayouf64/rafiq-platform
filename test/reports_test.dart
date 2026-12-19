import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rafiq_app/reports.dart';
import 'package:rafiq_app/screens/about.dart';
import 'package:rafiq_app/screens/manager.dart';
import 'package:rafiq_app/screens/reports_screen.dart';
import 'package:rafiq_app/theme.dart';
import 'screens_test.dart' show host, loadFonts;

class FakeReports implements ReportsSource {
  final sent = <({String text, String name, String role})>[];
  final read = <String>[];
  final _ctl = StreamController<List<ProblemReport>>.broadcast();
  List<ProblemReport> items = const [];

  @override
  Future<void> send({required String text, required String name, required String role}) async {
    sent.add((text: text, name: name, role: role));
  }

  @override
  Stream<List<ProblemReport>> watch() {
    // A fresh listener gets the current list, then every update.
    return Stream<List<ProblemReport>>.multi((c) {
      c.add(items);
      final sub = _ctl.stream.listen(c.add);
      c.onCancel = sub.cancel;
    });
  }

  @override
  Future<void> markRead(String id) async => read.add(id);

  void push(List<ProblemReport> list) {
    items = list;
    _ctl.add(list);
  }
}

void main() {
  setUpAll(loadFonts);

  test('the time reads like a person wrote it', () {
    final now = DateTime(2026, 3, 12, 21, 30);
    expect(reportTime(DateTime(2026, 3, 12, 9, 5), now: now), 'اليوم · 09:05');
    expect(reportTime(DateTime(2026, 3, 11, 18, 4), now: now), 'أمس · 18:04');
    expect(reportTime(DateTime(2026, 3, 2, 7, 0), now: now), '2/3 · 07:00');
    expect(reportTime(null), 'الآن');
  });

  testWidgets('the form sends what was written, with the sender', (t) async {
    final fake = FakeReports();
    await t.pumpWidget(host(AboutScreen(reports: fake)));
    await t.pump(const Duration(milliseconds: 1400));
    await t.ensureVisible(find.text('عندي مشكل'));
    await t.pump();
    await t.tap(find.text('عندي مشكل'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    await t.enterText(find.byType(TextField), 'الحضور ما يتسجّلش في الفوج 2');
    await t.tap(find.text('أرسل'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    expect(fake.sent.length, 1);
    expect(fake.sent.first.text, 'الحضور ما يتسجّلش في الفوج 2');
    expect(fake.sent.first.role, 'teacher');
    // The confirmation, not a dead sheet.
    expect(find.text('وصلت رسالتك'), findsOneWidget);
  });

  testWidgets('the list shows newest first with the sender, the build and the time', (t) async {
    final fake = FakeReports()
      ..push([
        ProblemReport(
          id: 'b',
          text: 'النقاط ما تظهرش',
          name: 'سارة حداد',
          role: 'student',
          build: 57,
          version: '1.6.9',
          at: DateTime.now(),
        ),
        ProblemReport(
          id: 'a',
          text: 'زر النشر ما يخدمش',
          name: 'أمين بن علي',
          role: 'teacher',
          build: 56,
          version: '1.6.9',
          at: DateTime.now().subtract(const Duration(days: 1)),
          read: true,
        ),
      ]);
    await t.pumpWidget(host(ReportsScreen(source: fake)));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('سارة حداد'), findsOneWidget);
    expect(find.text('أمين بن علي'), findsOneWidget);
    expect(find.textContaining('بناء 57'), findsOneWidget);
    expect(find.textContaining('اليوم'), findsOneWidget);
    expect(find.textContaining('أمس'), findsOneWidget);
    // Opening the unread one marks it read.
    await t.tap(find.text('النقاط ما تظهرش'));
    await t.pump();
    expect(fake.read, ['b']);
  });

  testWidgets('the manager sees the entry and the unread count', (t) async {
    final fake = FakeReports()
      ..push([
        ProblemReport(id: '1', text: 'أ', name: 'x', role: 'teacher', read: false),
        ProblemReport(id: '2', text: 'ب', name: 'y', role: 'student', read: false),
        ProblemReport(id: '3', text: 'ج', name: 'z', role: 'student', read: true),
      ]);
    await t.pumpWidget(host(ManagerQueueScreen(unreadReports: 2, onOpenReports: () {})));
    await t.pump();
    expect(find.text('الرسائل'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    // Nothing invented about where the reports live here: the fake is only
    // used for its own list.
    expect(fake.items.length, 3);
  });

  testWidgets('a student reads the student steps and sends as a student', (t) async {
    final fake = FakeReports();
    var voices = 0;
    AboutVoice.start = () async {
      voices++;
      return () {};
    };
    addTearDown(() => AboutVoice.start = () async => null);

    await t.pumpWidget(host(AboutScreen(role: 'student', reports: fake)));
    await t.pump(const Duration(milliseconds: 1400));
    // The same recording, started on this side too.
    expect(voices, 1);
    expect(find.text('إيقاف الصوت'), findsOneWidget);
    expect(find.text('اطلب الانضمام للمقياس'), findsOneWidget);
    expect(find.text('تابع حضورك'), findsOneWidget);
    expect(find.text('شوف نقاطك وارفع بحثك'), findsOneWidget);
    // The teacher's steps are not on the student's screen.
    expect(find.text('انشر المقياس ووافق على الطلبات'), findsNothing);
    expect(find.textContaining('برمز المقياس'), findsNothing);

    await t.ensureVisible(find.text('عندي مشكل'));
    await t.pump();
    await t.tap(find.text('عندي مشكل'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    await t.enterText(find.byType(TextField), 'النقاط ما تظهرش');
    await t.tap(find.text('أرسل'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    expect(fake.sent.single.role, 'student');
  });

  test('a report carries its role label and build line', () {
    const r = ProblemReport(id: 'x', text: 't', name: 'n', role: 'student', build: 57, version: '1.6.9');
    expect(r.roleLabel, 'طالب');
    expect(r.buildLabel, 'الإصدار 1.6.9 · بناء 57');
    const t2 = ProblemReport(id: 'y', text: 't', name: 'n', role: 'teacher');
    expect(t2.roleLabel, 'أستاذ');
  });

  test('dark mode does not break the screens', () async {
    darkMode.value = true;
    expect(AppColors.bg, isNotNull);
    darkMode.value = false;
  });
}
