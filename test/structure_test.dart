import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rafiq_app/auth_service.dart';
import 'package:rafiq_app/models.dart';
import 'package:rafiq_app/screens/portal.dart';
import 'package:rafiq_app/screens/structure_admin.dart';
import 'package:rafiq_app/screens/structure_picker.dart';
import 'package:rafiq_app/structure.dart';

import 'screens_test.dart' show host;

final src = FirestorePortalSource();

/// A slice of the real tree: his department, exactly as it is in the app.
UniStructure fixture() => const UniStructure(
      faculties: [
        FacNode(id: 'fac-8', name: 'كلية العلوم الإنسانية و الإجتماعية', order: 8, departments: [
          DepNode(id: 'dep-8-6', name: 'قسم علوم الإعلام و الإتصال', specialties: [
            SpecNode(
              id: 'sp-8-6-l1',
              name: 'جذع مشترك علوم إنسانية',
              cycle: 'ليسانس',
              year: 'ليسانس 1',
              aliases: ['علوم انسانية واجتماعية', 'علوم انسانية'],
            ),
            SpecNode(id: 'sp-8-6-lib-l2', name: 'علم المكتبات', cycle: 'ليسانس', year: 'ليسانس 2', parentId: 'sp-8-6-l1'),
            SpecNode(id: 'sp-8-6-icom-l2', name: 'علوم الإعلام والاتصال', cycle: 'ليسانس', year: 'ليسانس 2', parentId: 'sp-8-6-l1'),
            SpecNode(id: 'sp-8-6-l3-ittisal', name: 'اتصال', cycle: 'ليسانس', year: 'ليسانس 3', parentId: 'sp-8-6-icom-l2'),
            SpecNode(id: 'sp-8-6-l3-ielam', name: 'إعلام', cycle: 'ليسانس', year: 'ليسانس 3', parentId: 'sp-8-6-icom-l2'),
            SpecNode(id: 'sp-8-6-lib-l3', name: 'علم المكتبات', cycle: 'ليسانس', year: 'ليسانس 3', parentId: 'sp-8-6-lib-l2'),
          ]),
        ]),
      ],
    );

CatalogEntry entry({String specialtyId = '', String specialty = 'علوم انسانية واجتماعية'}) => CatalogEntry(
      id: 'x',
      module: 'مدخل الى علم المكتبات',
      specialty: specialty,
      year: 'ليسانس 1',
      groups: const ['01'],
      code: 'u7qj638m',
      specialtyId: specialtyId,
    );

Account student({String specialtyId = '', String specialty = 'علوم انسانية واجتماعية'}) => Account(
      role: 'student',
      first: 'طالب',
      last: 'اختبار',
      bac: '202300000000',
      specialty: specialty,
      specialtyId: specialtyId,
      year: 'ليسانس 1',
      group: '01',
    );

void main() {
  test('the tree keeps its shape through a round trip', () {
    final s = fixture();
    final back = UniStructure.fromMap(s.toMap());
    expect(back.faculties.length, 1);
    expect(back.faculties.first.departments.first.specialties.length, 6);
    expect(back.specialty('sp-8-6-l3-ielam')?.parentId, 'sp-8-6-icom-l2');
    expect(back.specialty('sp-8-6-l3-ielam')?.year, 'ليسانس 3');
  });

  test('the path of a specialty names all four levels', () {
    final s = fixture();
    expect(
      s.pathOf('sp-8-6-l1'),
      'كلية العلوم الإنسانية و الإجتماعية ← قسم علوم الإعلام و الإتصال ← ليسانس 1 ← جذع مشترك علوم إنسانية',
    );
    expect(s.pathOf(''), '');
    expect(s.pathOf('nope'), '');
  });

  test('ids decide when both sides carry one, and two branches never merge', () {
    final s = fixture();
    // Same name, two years: the id keeps them apart.
    expect(
      specialtyFits(
          moduleId: 'sp-8-6-lib-l2',
          moduleText: 'علم المكتبات',
          accountId: 'sp-8-6-lib-l3',
          accountText: 'علم المكتبات',
          structure: s),
      isFalse,
    );
    expect(
      specialtyFits(
          moduleId: 'sp-8-6-lib-l2',
          moduleText: 'علم المكتبات',
          accountId: 'sp-8-6-lib-l2',
          accountText: 'علم المكتبات',
          structure: s),
      isTrue,
    );
  });

  test('an account with only text still lands on the node, by name or alias', () {
    final s = fixture();
    for (final typed in ['علوم انسانية واجتماعية', 'علوم انسانية', 'جذع مشترك علوم إنسانية']) {
      expect(
        specialtyFits(
            moduleId: 'sp-8-6-l1', moduleText: 'علوم انسانية واجتماعية', accountId: '', accountText: typed, structure: s),
        isTrue,
        reason: typed,
      );
    }
    expect(
      specialtyFits(moduleId: 'sp-8-6-l1', moduleText: 'علوم انسانية واجتماعية', accountId: '', accountText: 'حقوق', structure: s),
      isFalse,
    );
  });

  test('a module not linked to the tree behaves exactly as before', () {
    final s = fixture();
    // No ids at all: the text comparison decides. The short form and the
    // composite form name the same specialty, so they fit each other.
    expect(src.fitsProfile(entry(), student(), s), isTrue);
    expect(src.fitsProfile(entry(specialty: 'علوم انسانية'), student(specialty: 'علوم انسانية واجتماعية'), s),
        isTrue);
    // A different specialty still does not fit.
    expect(src.fitsProfile(entry(specialty: 'حقوق'), student(specialty: 'علوم انسانية واجتماعية'), s), isFalse);
    // Without the structure loaded the same rule applies.
    expect(src.fitsProfile(entry(), student()), isTrue);
  });

  test('a module linked to a node the account is not in does not show', () {
    final s = fixture();
    final linked = entry(specialtyId: 'sp-8-6-lib-l2', specialty: 'علم المكتبات');
    final inOther = student(specialtyId: 'sp-8-6-icom-l2', specialty: 'علوم الإعلام والاتصال');
    expect(src.fitsProfile(linked, inOther, s), isFalse);
    final same = student(specialtyId: 'sp-8-6-lib-l2', specialty: 'علم المكتبات');
    expect(src.fitsProfile(linked, same, s), isTrue);
  });

  testWidgets('the admin screen draws the tree and adds a faculty', (t) async {
    t.view.physicalSize = const Size(1080, 2200);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    UniStructure? saved;
    await t.pumpWidget(host(StructureAdminScreen(
      loader: () async => fixture(),
      saver: (s) async => saved = s,
    )));
    await t.pump();
    await t.pump(const Duration(milliseconds: 200));

    expect(find.text('لوحة التحكم'), findsOneWidget);
    expect(find.text('كلية العلوم الإنسانية و الإجتماعية'), findsOneWidget);
    // Open the faculty to reach the department and its branches.
    await t.tap(find.text('كلية العلوم الإنسانية و الإجتماعية'));
    await t.pump();
    expect(find.text('قسم علوم الإعلام و الإتصال'), findsOneWidget);
    expect(find.text('• جذع مشترك علوم إنسانية'), findsOneWidget);
    expect(find.text('• إعلام'), findsOneWidget);

    await t.tap(find.text('إضافة كلية أو معهد'));
    await t.pump();
    await t.enterText(find.byType(TextField).last, 'كلية جديدة');
    await t.tap(find.text('حفظ'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 200));
    await t.tap(find.text('كلية'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 200));

    expect(saved, isNotNull);
    expect(saved!.faculties.length, 2);
    expect(saved!.faculties.last.name, 'كلية جديدة');
    expect(find.text('كلية جديدة'), findsOneWidget);
  });

  testWidgets('the picker walks كلية ← قسم ← شعبة and returns the node', (t) async {
    t.view.physicalSize = const Size(1080, 1800);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    StructureOption? picked;
    await t.pumpWidget(host(Builder(builder: (c) => TextButton(
      onPressed: () async {
        picked = await pickStructureSpecialty(c, fixture());
      },
      child: const Text('افتح'),
    ))));
    await t.tap(find.text('افتح'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));

    await t.tap(find.text('كلية العلوم الإنسانية و الإجتماعية'));
    await t.pump();
    await t.tap(find.text('قسم علوم الإعلام و الإتصال'));
    await t.pump();
    await t.tap(find.text('إعلام'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));

    expect(picked, isNotNull);
    expect(picked!.specialty.id, 'sp-8-6-l3-ielam');
    expect(picked!.facultyId, 'fac-8');
    expect(picked!.departmentId, 'dep-8-6');
    expect(picked!.path, contains('ليسانس 3'));
  });
}
