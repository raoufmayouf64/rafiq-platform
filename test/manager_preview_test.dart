import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq_app/models.dart';
import 'package:rafiq_app/screens/manager.dart';
import 'package:rafiq_app/store.dart';
import 'screens_test.dart' show host, shot, loadFonts, shotsDir;

void main() {
  testWidgets('manager queue preview', (t) async {
    t.view.physicalSize = const Size(1080, 3300);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    await t.runAsync(loadFonts);
    final store = MemoryStore();
    store.verifications.addAll(const [
      PendingVerification(uid: '2024004', name: 'يوسف بلحاج', specialty: 'علوم الإعلام والاتصال', year: 'ليسانس 3', group: 'فوج 3'),
      PendingVerification(uid: '2024007', name: 'نور الهدى عمراني', specialty: 'علم المكتبات', year: 'ماستر 1', group: 'فوج 4'),
      PendingVerification(uid: '2024008', name: 'عبد الرحمان صافي', specialty: 'علم الاجتماع', year: 'ليسانس 2', group: 'فوج 2'),
    ]);
    store.pendingTeachers.addAll(const [
      PendingTeacher(uid: 't4', name: 'أ. سعاد بلقاسم', email: 's.belkacem@univ-tlemcen.dz'),
      PendingTeacher(uid: 't5', name: 'أ. محمد الأمين شريف', email: 'm.cherif@univ-oran1.dz'),
    ]);
    await t.pumpWidget(host(ManagerScreen(store: store)));
    await t.pump();
    await t.pump(const Duration(milliseconds: 60));
    await shot(t, 'manager_01_queue');
    final dir = shotsDir;
    if (dir != null) {
      final f = File('$dir/manager_01_queue.png');
      if (f.existsSync()) {
        final b64 = base64Encode(f.readAsBytesSync());
        for (var i = 0; i < b64.length; i += 400) {
          final end = (i + 400 < b64.length) ? i + 400 : b64.length;
          // ignore: avoid_print
          print('SHOTCHUNK:${i ~/ 400}:${b64.substring(i, end)}');
        }
      }
    }
  });

  testWidgets('manager queue: a decision writes and the row leaves', (t) async {
    t.view.physicalSize = const Size(1080, 3300);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    await t.runAsync(loadFonts);
    final store = MemoryStore();
    store.verifications.addAll(const [
      PendingVerification(uid: '2024004', name: 'يوسف بلحاج', specialty: 'علوم الإعلام والاتصال', year: 'ليسانس 3', group: 'فوج 3'),
      PendingVerification(uid: '2024007', name: 'نور الهدى عمراني', specialty: 'علم المكتبات', year: 'ماستر 1', group: 'فوج 4'),
    ]);
    store.pendingTeachers.add(const PendingTeacher(uid: 't4', name: 'أ. سعاد بلقاسم', email: 's.belkacem@univ-tlemcen.dz'));
    await t.pumpWidget(host(ManagerScreen(store: store)));
    await t.pump();
    await t.pump(const Duration(milliseconds: 60));
    await t.tap(find.widgetWithText(FilledButton, 'قبول').first);
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    expect(store.reviewed, contains('2024004:ok:'));
    await shot(t, 'manager_02_after_accept');
  });
}
