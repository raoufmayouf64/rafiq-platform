import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rafiq_app/reports.dart';
import 'package:rafiq_app/screens/manager.dart';
import 'package:rafiq_app/screens/reports_screen.dart';
import 'screens_test.dart' show host, shot, loadFonts;

class _Fake implements ReportsSource {
  _Fake(this.items);
  final List<ProblemReport> items;
  @override
  Future<void> send({required String text, required String name, required String role}) async {}
  @override
  Stream<List<ProblemReport>> watch() => Stream.value(items);
  @override
  Future<void> markRead(String id) async {}
}

void main() {
  testWidgets('reports preview: the manager entry and the list', (t) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    await t.runAsync(loadFonts);

    await t.pumpWidget(host(ManagerQueueScreen(
      unreadReports: 3,
      onOpenReports: () {},
      cards: const [
        CardQueueItem(uid: 'u1', name: 'سارة حداد', regNo: '35642155', specialty: 'علوم انسانية', year: 'ليسانس 1', group: 'فوج 7'),
      ],
      teachers: const [TeacherQueueItem(uid: 't1', name: 'أمين بن علي', email: 'amine@univ-msila.dz')],
    )));
    await t.pump(const Duration(milliseconds: 300));
    await shot(t, 'r1_manager_entry');

    final now = DateTime.now();
    await t.pumpWidget(host(ReportsScreen(
      source: _Fake([
        ProblemReport(
          id: 'a',
          text: 'الحضور ما يتسجّلش في الفوج 2، كل مرة يعطيني خطأ وقت الحفظ.',
          name: 'سارة حداد',
          role: 'student',
          build: 57,
          version: '1.6.9',
          at: now.subtract(const Duration(minutes: 20)),
        ),
        ProblemReport(
          id: 'b',
          text: 'زر النشر ما يخدمش مع المقياس الثاني.',
          name: 'أمين بن علي',
          role: 'teacher',
          build: 56,
          version: '1.6.9',
          at: now.subtract(const Duration(days: 1)),
          read: true,
        ),
        ProblemReport(
          id: 'c',
          text: 'ما لقيتش مكان النقاط في التطبيق.',
          name: 'ياسمين بلقاسم',
          role: 'student',
          build: 57,
          version: '1.6.9',
          at: now.subtract(const Duration(days: 3)),
        ),
      ]),
    )));
    await t.pump(const Duration(milliseconds: 300));
    await shot(t, 'r2_reports');
  });
}
