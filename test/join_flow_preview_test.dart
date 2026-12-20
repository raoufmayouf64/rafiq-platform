import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:rafiq_app/app_state.dart';
import 'package:rafiq_app/models.dart';
import 'package:rafiq_app/screens/requests.dart';
import 'package:rafiq_app/screens/students.dart';
import 'package:rafiq_app/store.dart';

import 'screens_test.dart' show host, shot, loadFonts;

/// His scenario: a first-year student from the humanities core, group 7, who is
/// not in the teacher's roster.
AppState _app() {
  final store = MemoryStore(Snapshot(
    course: const Course(portalCode: 'abc12345', name: 'مدخل الى علم المكتبات'),
    students: const [],
    sessions: const [], attendance: const {}, grades: const {},
  ));
  store.requests.addAll(const [
    JoinRequest(uid: 'u7', bac: '2024007', name: 'أمين بن علي', group: 'فوج 7', first: 'أمين', last: 'بن علي'),
  ]);
  return AppState(store);
}

void main() {
  setUpAll(loadFonts);

  testWidgets('1 the request as the teacher receives it', (t) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    final app = _app();
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await t.pumpWidget(host(ChangeNotifierProvider.value(value: app, child: const RequestsScreen())));
    await t.pump();
    await t.pump();
    await shot(t, 'jf1_request');
  });

  testWidgets('2 the group list, his choice selected', (t) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    final app = _app();
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await t.pumpWidget(host(ChangeNotifierProvider.value(value: app, child: const RequestsScreen())));
    await t.pump();
    await t.pump();
    await t.tap(find.text('قبول وتغيير الفوج').first);
    await t.pumpAndSettle();
    await shot(t, 'jf2_group_list');
  });

  testWidgets('3 the student in the roster under his group', (t) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    final store = MemoryStore(Snapshot(
      course: const Course(portalCode: 'abc12345', name: 'مدخل الى علم المكتبات'),
      students: const [
        Student(id: 's7', regNo: '2024007', firstName: 'أمين', lastName: 'بن علي', group: 'فوج 7'),
      ],
      sessions: const [], attendance: const {}, grades: const {},
    ));
    final app = AppState(store);
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await t.pumpWidget(host(ChangeNotifierProvider.value(value: app, child: const StudentsScreen())));
    await t.pump();
    await t.pump();
    await t.tap(find.text('فوج 7'));
    await t.pumpAndSettle();
    await shot(t, 'jf3_roster');
  });
}
