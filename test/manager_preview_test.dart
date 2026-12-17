import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq_app/screens/manager.dart';
import 'screens_test.dart' show host, shot, loadFonts, shotsDir;

void main() {
  testWidgets('manager queue preview', (t) async {
    t.view.physicalSize = const Size(1080, 2200);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    await t.runAsync(loadFonts);
    await t.pumpWidget(host(ManagerQueueScreen(
      cards: const [
        CardQueueItem(uid: 's4', name: 'يوسف بلحاج', regNo: '2024004', specialty: 'علوم الإعلام والاتصال', year: 'ليسانس 3', group: 'فوج 3'),
        CardQueueItem(uid: 's7', name: 'نور الهدى عمراني', regNo: '2024007', specialty: 'علم المكتبات', year: 'ماستر 1', group: 'فوج 4'),
        CardQueueItem(uid: 's8', name: 'عبد الرحمان صافي', regNo: '2024008', specialty: 'علم الاجتماع', year: 'ليسانس 2', group: 'فوج 2'),
      ],
      teachers: const [
        TeacherQueueItem(uid: 't4', name: 'أ. سعاد بلقاسم', email: 's.belkacem@univ-tlemcen.dz', institution: 'جامعة تلمسان'),
        TeacherQueueItem(uid: 't5', name: 'أ. محمد الأمين شريف', email: 'm.cherif@univ-oran1.dz', institution: 'جامعة وهران 1'),
      ],
      onApproveCard: (_) {},
      onRejectCard: (_) {},
      onApproveTeacher: (_) {},
      onRejectTeacher: (_) {},
    )));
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
}
