import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rafiq_app/auth_service.dart';
import 'package:rafiq_app/models.dart';
import 'package:rafiq_app/screens/login.dart';
import 'package:rafiq_app/screens/portal.dart';
import 'package:rafiq_app/screens/structure_admin.dart';
import 'package:rafiq_app/screens/structure_picker.dart';
import 'package:rafiq_app/structure.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'screens_test.dart' show host, shot, loadFonts;

/// The tree exactly as it is seeded live, exported from the project itself, so
/// the frame shows the real 9 bodies and their 39 departments.
UniStructure liveStructure() {
  final f = File('test/fixtures/structure_university.json');
  if (!f.existsSync()) return previewStructure();
  return UniStructure.fromMap(Map<String, dynamic>.from(jsonDecode(f.readAsStringSync()) as Map));
}

/// A small slice, used where the whole tree would only add noise.
UniStructure previewStructure() => const UniStructure(faculties: [
      FacNode(id: 'fac-8', name: 'كلية العلوم الإنسانية و الإجتماعية', order: 8, departments: [
        DepNode(id: 'dep-8-6', name: 'قسم علوم الإعلام و الإتصال', specialties: [
          SpecNode(
            id: 'sp-8-6-l1',
            name: 'جذع مشترك علوم إنسانية',
            cycle: 'ليسانس',
            year: 'ليسانس 1',
            aliases: ['علوم انسانية واجتماعية'],
          ),
          SpecNode(id: 'sp-8-6-lib-l2', name: 'علم المكتبات', cycle: 'ليسانس', year: 'ليسانس 2', parentId: 'sp-8-6-l1'),
          SpecNode(id: 'sp-8-6-icom-l2', name: 'علوم الإعلام والاتصال', cycle: 'ليسانس', year: 'ليسانس 2', parentId: 'sp-8-6-l1'),
          SpecNode(id: 'sp-8-6-l3-ittisal', name: 'اتصال', cycle: 'ليسانس', year: 'ليسانس 3', parentId: 'sp-8-6-icom-l2'),
          SpecNode(id: 'sp-8-6-l3-ielam', name: 'إعلام', cycle: 'ليسانس', year: 'ليسانس 3', parentId: 'sp-8-6-icom-l2'),
          SpecNode(id: 'sp-8-6-lib-l3', name: 'علم المكتبات', cycle: 'ليسانس', year: 'ليسانس 3', parentId: 'sp-8-6-lib-l2'),
          SpecNode(id: 'sp-8-6-m1', name: 'اتصال وعلاقات عامة', cycle: 'ماستر', year: 'ماستر 1'),
        ]),
        DepNode(id: 'dep-8-1', name: 'قسم العلوم الإسلامية', specialties: [
          SpecNode(id: 'sp-8-1-1', name: 'الشريعة', cycle: 'ليسانس', year: 'ليسانس 2'),
          SpecNode(id: 'sp-8-1-2', name: 'أصول الدين', cycle: 'ليسانس', year: 'ليسانس 2'),
        ]),
      ]),
      FacNode(id: 'fac-1', name: 'كلية التكنولوجيا', order: 1, departments: [
        DepNode(id: 'dep-1-1', name: 'قسم الهندسة المدنية', specialties: [
          SpecNode(id: 'sp-1-1-1', name: 'هندسة مدنية', cycle: 'ليسانس', year: 'ليسانس 1'),
        ]),
      ]),
    ]);

class _Source extends PortalSource {
  @override
  Future<PortalData?> fetch(String code, String regNo) async => null;
  @override
  Future<List<ModuleCard>> cards(Account a) async => [
        const ModuleCard(
          CatalogEntry(
            id: 'x',
            module: 'مدخل الى علم المكتبات',
            specialty: 'علوم انسانية واجتماعية',
            year: 'ليسانس 1',
            groups: ['01'],
            code: 'u7qj638m',
            specialtyId: 'sp-8-6-l1',
          ),
          CardState.approved,
          matched: true,
          prof: 'غزال',
        ),
      ];
}

void main() {
  setUpAll(() async {
    await loadFonts();
    SharedPreferences.setMockInitialValues({});
    StructureSource.setCache(previewStructure());
  });

  testWidgets('the admin tree', (t) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    await t.pumpWidget(host(StructureAdminScreen(
      loader: () async => liveStructure(),
      saver: (_) async {},
    )));
    await t.pump();
    await t.pump(const Duration(milliseconds: 200));
    await shot(t, 'st1_admin_tree');

    // His faculty, open: six departments, his own with its years and branches.
    final his = find.text('كلية العلوم الإنسانية و الإجتماعية');
    await t.ensureVisible(his);
    await t.pump();
    await t.tap(his);
    await t.pump();
    await t.pump(const Duration(milliseconds: 200));
    // The common cores sit at the faculty level, above the departments.
    await t.ensureVisible(find.text('جذع مشترك علوم إنسانية'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 200));
    await shot(t, 'st4_faculty_year_one');
    await t.ensureVisible(find.text('قسم علوم الإعلام و الإتصال'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 200));
    await shot(t, 'st1b_his_faculty');
  });


  testWidgets('the four selectors, one at a time', (t) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    StructureSource.setCache(liveStructure());
    await t.pumpWidget(host(AuthScreen(service: FirebaseAuthService(listsLoader: () async => const CatalogLists()))));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    await t.tap(find.text('إنشاء حساب جديد'));
    await t.pumpAndSettle();
    await t.tap(find.text('طالب'));
    await t.pumpAndSettle();
    await t.pump(const Duration(milliseconds: 600));
    await t.pumpAndSettle();
    await shot(t, 'pk0_closed');

    await t.ensureVisible(find.text('اختر الكلية'));
    await t.pumpAndSettle();
    await t.tap(find.text('اختر الكلية'));
    await t.pumpAndSettle();
    await shot(t, 'pk1_faculty');
    await t.tap(find.text('كلية العلوم الإنسانية و الإجتماعية').last);
    await t.pumpAndSettle();

    await t.ensureVisible(find.text('اختر القسم أو الجذع'));
    await t.pumpAndSettle();
    await t.tap(find.text('اختر القسم أو الجذع'));
    await t.pumpAndSettle();
    await shot(t, 'pk2_department');
    await t.tap(find.text('قسم علوم الإعلام و الإتصال').last);
    await t.pumpAndSettle();

    await t.ensureVisible(find.text('اختر السنة'));
    await t.pumpAndSettle();
    await t.tap(find.text('اختر السنة'));
    await t.pumpAndSettle();
    await shot(t, 'pk3_year');
    await t.tap(find.text('ليسانس 2').last);
    await t.pumpAndSettle();

    await t.ensureVisible(find.text('اختر التخصص'));
    await t.pumpAndSettle();
    await t.tap(find.text('اختر التخصص'));
    await t.pumpAndSettle();
    await shot(t, 'pk4_specialty');
    await t.tap(find.text('علم المكتبات').last);
    await t.pumpAndSettle();
    await shot(t, 'pk5_path');
  });


  testWidgets('a first-year student picks the core, and the path stops there', (t) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    StructureSource.setCache(liveStructure());
    await t.pumpWidget(host(AuthScreen(service: FirebaseAuthService(listsLoader: () async => const CatalogLists()))));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    await t.tap(find.text('إنشاء حساب جديد'));
    await t.pumpAndSettle();
    await t.tap(find.text('طالب'));
    await t.pumpAndSettle();
    await t.pump(const Duration(milliseconds: 600));
    await t.pumpAndSettle();

    await t.ensureVisible(find.text('اختر الكلية'));
    await t.pumpAndSettle();
    await t.tap(find.text('اختر الكلية'));
    await t.pumpAndSettle();
    await t.tap(find.text('كلية العلوم الإنسانية و الإجتماعية').last);
    await t.pumpAndSettle();

    await t.ensureVisible(find.text('اختر القسم أو الجذع'));
    await t.pumpAndSettle();
    await t.tap(find.text('اختر القسم أو الجذع'));
    await t.pumpAndSettle();
    await shot(t, 'pk6_cores_and_departments');
    await t.tap(find.text('جذع مشترك علوم إنسانية').last);
    await t.pumpAndSettle();
    await shot(t, 'pk7_core_path');
    expect(find.textContaining('جذع مشترك علوم إنسانية'), findsWidgets);
    expect(find.textContaining('ليسانس 1'), findsWidgets);
  });


  testWidgets('a first-year student picks his group from the branch', (t) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    StructureSource.setCache(liveStructure());
    await t.pumpWidget(host(AuthScreen(service: FirebaseAuthService(listsLoader: () async => const CatalogLists()))));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    await t.tap(find.text('إنشاء حساب جديد'));
    await t.pumpAndSettle();
    await t.tap(find.text('طالب'));
    await t.pumpAndSettle();
    await t.pump(const Duration(milliseconds: 600));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('اختر الكلية'));
    await t.pumpAndSettle();
    await t.tap(find.text('اختر الكلية'));
    await t.pumpAndSettle();
    await t.tap(find.text('كلية العلوم الإنسانية و الإجتماعية').last);
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('اختر القسم أو الجذع'));
    await t.pumpAndSettle();
    await t.tap(find.text('اختر القسم أو الجذع'));
    await t.pumpAndSettle();
    await t.tap(find.text('جذع مشترك علوم إنسانية').last);
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('اختر الفوج'));
    await t.pumpAndSettle();
    await shot(t, 'gr1_signup_group');
    await t.tap(find.text('اختر الفوج'));
    await t.pumpAndSettle();
    await shot(t, 'gr2_group_list');
    await t.tap(find.text('فوج 2').last);
    await t.pumpAndSettle();
    await shot(t, 'gr3_group_chosen');
    expect(find.textContaining('فوج 2'), findsWidgets);
  });

  testWidgets('the picker, open on his department', (t) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    await t.pumpWidget(host(Builder(builder: (c) => Center(
      child: TextButton(
        onPressed: () => pickStructureSpecialty(c, previewStructure(),
            facultyId: 'fac-8', departmentId: 'dep-8-6'),
        child: const Text('افتح'),
      ),
    ))));
    await t.tap(find.text('افتح'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    await shot(t, 'st2_picker');
  });

  testWidgets('the student sees the module under its path', (t) async {
    t.view.physicalSize = const Size(1080, 2200);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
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
    await t.pump(const Duration(milliseconds: 400));
    await shot(t, 'st3_student_card');
  });
}
