import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rafiq_app/auth_service.dart';
import 'package:rafiq_app/models.dart';
import 'package:rafiq_app/reports.dart';
import 'package:rafiq_app/screens/about.dart';
import 'package:rafiq_app/screens/portal.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'screens_test.dart' show host, shot, loadFonts;

class _Source extends PortalSource {
  @override
  Future<PortalData?> fetch(String code, String regNo) async => null;
  @override
  Future<List<ModuleCard>> cards(Account a) async => [
        ModuleCard(
            const CatalogEntry(
                id: '1',
                module: 'مدخل الى علم المكتبات',
                specialty: 'علوم انسانية واجتماعية',
                year: 'ليسانس 1',
                groups: ['01'],
                code: 'c1'),
            CardState.approved,
            matched: true,
            research: 'أثر الرقمنة على المكتبات الجامعية'),
      ];
}

class _Fake implements ReportsSource {
  @override
  Future<void> send({required String text, required String name, required String role}) async {}
  @override
  Stream<List<ProblemReport>> watch() => const Stream.empty();
  @override
  Future<void> markRead(String id) async {}
}

void main() {
  testWidgets('student about preview: the entry in the drawer, then the screen', (t) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({});
    await t.runAsync(loadFonts);

    const a = Account(
      role: 'student',
      first: 'عبد رؤوف',
      last: '',
      bac: '202335614219',
      specialty: 'علوم انسانية واجتماعية',
      year: 'ليسانس 1',
      group: '01',
    );
    await t.pumpWidget(host(StudentHome(source: _Source(), account: a)));
    await t.pump(const Duration(milliseconds: 600));
    await t.pump(const Duration(milliseconds: 600));
    await t.tap(find.byKey(const ValueKey('student-menu')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    await shot(t, 's1_student_drawer');

    // The About screen on its own canvas, tall enough for the whole card.
    t.view.physicalSize = const Size(1080, 3100);
    await t.pump();

    AboutVoice.start = () async => () {};
    addTearDown(() => AboutVoice.start = () async => null);
    await t.pumpWidget(host(AboutScreen(role: 'student', reports: _Fake())));
    await shot(t, 's2_student_first');
    await t.pump(const Duration(milliseconds: 300));
    await shot(t, 's3_student_mid');
    await t.pump(const Duration(milliseconds: 1100));
    await shot(t, 's4_student_settled');
  });
}
