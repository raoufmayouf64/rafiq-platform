import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:rafiq_app/app_state.dart';
import 'package:rafiq_app/screens/more.dart';
import 'package:rafiq_app/structure.dart';

import 'screens_test.dart' show host, shot, seeded, loadFonts;

UniStructure liveStructure() {
  final f = File('test/fixtures/structure_university.json');
  if (!f.existsSync()) return UniStructure.empty;
  return UniStructure.fromMap(Map<String, dynamic>.from(jsonDecode(f.readAsStringSync()) as Map));
}

void main() {

  testWidgets('the teacher finds the link in Settings', (t) async {
    t.view.physicalSize = const Size(1080, 2200);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    await t.runAsync(loadFonts);
    StructureSource.setCache(liveStructure());
    final app = (await t.runAsync(seeded))!;
    // The module as it is live: linked to year one of his department.
    await t.runAsync(() => app.store.saveCourse(app.snap.course.copyWith(
          name: 'مدخل الى علم المكتبات',
          specialty: 'علوم انسانية واجتماعية',
          level: 'ليسانس 1',
          facultyId: 'fac-8',
          departmentId: 'dep-8-6',
          specialtyId: 'sp-8-6-l1',
        )));
    await t.pumpWidget(host(ChangeNotifierProvider<AppState>.value(
      value: app,
      child: const SettingsScreen(),
    )));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    await t.ensureVisible(find.text('موقع المقياس في الجامعة'));
    await t.pump();
    await shot(t, 't1_settings_link');
  });

  testWidgets('the course card names the place in the tree', (t) async {
    t.view.physicalSize = const Size(1080, 2200);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    await t.runAsync(loadFonts);
    StructureSource.setCache(liveStructure());
    final app = (await t.runAsync(seeded))!;
    await t.runAsync(() => app.store.saveCourse(app.snap.course.copyWith(
          name: 'مدخل الى علم المكتبات',
          specialty: 'علوم انسانية واجتماعية',
          level: 'ليسانس 1',
          facultyId: 'fac-8',
          departmentId: 'dep-8-6',
          specialtyId: 'sp-8-6-l1',
        )));
    await t.pumpWidget(host(ChangeNotifierProvider<AppState>.value(
      value: app,
      child: const CourseScreen(),
    )));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    await shot(t, 't2_course_card');
  });

  testWidgets('the editor shows the card with the path', (t) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    await t.runAsync(loadFonts);
    StructureSource.setCache(liveStructure());
    final app = (await t.runAsync(seeded))!;
    await t.runAsync(() => app.store.saveCourse(app.snap.course.copyWith(
          name: 'مدخل الى علم المكتبات',
          specialty: 'علوم انسانية واجتماعية',
          level: 'ليسانس 1',
          facultyId: 'fac-8',
          departmentId: 'dep-8-6',
          specialtyId: 'sp-8-6-l1',
        )));
    await t.pumpWidget(host(ChangeNotifierProvider<AppState>.value(
      value: app,
      child: const CourseEditor(),
    )));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    await shot(t, 't3_editor_card');
  });
}
