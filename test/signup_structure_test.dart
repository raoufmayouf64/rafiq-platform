import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rafiq_app/auth_service.dart';
import 'package:rafiq_app/models.dart';
import 'package:rafiq_app/screens/login.dart';
import 'package:rafiq_app/structure.dart';

import 'screens_test.dart' show host, shot, loadFonts;

UniStructure fixture() => const UniStructure(faculties: [
      FacNode(id: 'fac-8', name: 'كلية العلوم الإنسانية و الإجتماعية', departments: [
        DepNode(id: 'dep-8-6', name: 'قسم علوم الإعلام و الإتصال', specialties: [
          SpecNode(id: 'sp-8-6-l1', name: 'جذع مشترك علوم إنسانية', cycle: 'ليسانس', year: 'ليسانس 1'),
          SpecNode(id: 'sp-8-6-lib-l2', name: 'علم المكتبات', cycle: 'ليسانس', year: 'ليسانس 2'),
        ]),
      ]),
    ]);

/// Records what the screen actually hands to signUp.
class _Rec extends FirebaseAuthService {
  _Rec() : super(listsLoader: () async => const CatalogLists());
  Map<String, String>? captured;
  @override
  Future<void> signUp({
    required String role,
    required String first,
    required String last,
    required String email,
    required String password,
    String bac = '',
    String specialty = '',
    String year = '',
    String group = '',
    String facultyId = '',
    String departmentId = '',
    String specialtyId = '',
  }) async {
    captured = {
      'role': role,
      'specialty': specialty,
      'year': year,
      'facultyId': facultyId,
      'departmentId': departmentId,
      'specialtyId': specialtyId,
      'group': group,
    };
  }
}

void main() {
  setUpAll(loadFonts);

  testWidgets('student sign-up offers the tree, and stores ids not text', (t) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    StructureSource.setCache(fixture());
    final svc = _Rec();

    await t.pumpWidget(host(AuthScreen(service: svc)));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));

    // Ask for an account, as a student.
    await t.tap(find.text('إنشاء حساب جديد'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 200));
    await t.tap(find.text('طالب'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));

    // The picker is there, before any typing, and it is the only way in:
    // no free-text specialty, no year of his own, no group field at all.
    expect(find.text('اختر الكلية'), findsOneWidget);
    expect(find.text('اختر القسم أو الجذع'), findsOneWidget);
    expect(find.text('اختر السنة'), findsOneWidget);
    expect(find.text('اختر التخصص'), findsOneWidget);
    expect(find.textContaining('نحمّل هيكل الجامعة'), findsNothing);
    expect(find.textContaining('تعذر تحميل هيكل الجامعة'), findsNothing);
    expect(find.widgetWithText(TextField, 'التخصص'), findsNothing);
    expect(find.widgetWithText(TextField, 'السنة'), findsNothing);
    expect(find.widgetWithText(TextField, 'الفوج'), findsNothing);
    await shot(t, 'sg1_signup_picker');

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
    await t.tap(find.text('قسم علوم الإعلام و الإتصال').last);
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('اختر السنة'));
    await t.pumpAndSettle();
    await t.tap(find.text('اختر السنة'));
    await t.pumpAndSettle();
    await t.tap(find.text('ليسانس 2').last);
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('اختر التخصص'));
    await t.pumpAndSettle();
    await t.tap(find.text('اختر التخصص'));
    await t.pumpAndSettle();
    await t.tap(find.text('علم المكتبات').last);
    await t.pumpAndSettle();

    // The choice shows as one read-only path line, and still no inputs.
    expect(find.textContaining('علم المكتبات'), findsWidgets);
    expect(find.text('موقعك في الجامعة'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'التخصص'), findsNothing);
    expect(find.widgetWithText(TextField, 'السنة'), findsNothing);
    expect(find.widgetWithText(TextField, 'الفوج'), findsNothing);
    await shot(t, 'sg2_signup_picked');

    // Fill the rest and submit.
    await t.enterText(find.widgetWithText(TextField, 'رقم التسجيل'), '202300000001');
    await t.enterText(find.widgetWithText(TextField, 'الاسم'), 'طالب');
    await t.enterText(find.widgetWithText(TextField, 'اللقب'), 'اختبار');
    await t.enterText(find.widgetWithText(TextField, 'البريد الإلكتروني'), 'a@b.dz');
    await t.enterText(find.widgetWithText(TextField, 'كلمة السر'), 'password1');
    await t.pump();

    await t.ensureVisible(find.text('إنشاء الحساب').last);
    await t.tap(find.text('إنشاء الحساب').last);
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));

    final c = svc.captured;
    expect(c, isNotNull);
    expect(c!['specialtyId'], 'sp-8-6-lib-l2');
    expect(c['facultyId'], 'fac-8');
    expect(c['departmentId'], 'dep-8-6');
    expect(c['specialty'], 'علم المكتبات');
    expect(c['year'], 'ليسانس 2');
    expect(c['group'], '');
  });

  testWidgets('a student cannot submit without choosing from the tree', (t) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    StructureSource.setCache(fixture());
    final svc = _Rec();

    await t.pumpWidget(host(AuthScreen(service: svc)));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.text('إنشاء حساب جديد'));
    await t.pump();
    await t.tap(find.text('طالب'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));

    await t.enterText(find.widgetWithText(TextField, 'رقم التسجيل'), '202300000001');
    await t.enterText(find.widgetWithText(TextField, 'الاسم'), 'طالب');
    await t.enterText(find.widgetWithText(TextField, 'اللقب'), 'اختبار');
    await t.enterText(find.widgetWithText(TextField, 'البريد الإلكتروني'), 'a@b.dz');
    await t.enterText(find.widgetWithText(TextField, 'كلمة السر'), 'password1');
    await t.pump();
    await t.ensureVisible(find.text('إنشاء الحساب').last);
    await t.tap(find.text('إنشاء الحساب').last);
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));

    expect(svc.captured, isNull);
    expect(find.textContaining('اختر مسارك من هيكل الجامعة'), findsOneWidget);
  });

  testWidgets('the teacher path asks for nothing but his own details', (t) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    StructureSource.setCache(fixture());

    await t.pumpWidget(host(AuthScreen(service: _Rec())));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.text('إنشاء حساب جديد'));
    await t.pumpAndSettle();
    await t.pump(const Duration(milliseconds: 600));
    await t.pumpAndSettle();

    // teacher is the default tab: his name, his mailbox, his password, and no
    // tree at all. Where his module sits is chosen when he creates it.
    expect(find.widgetWithText(TextField, 'الاسم'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'اللقب'), findsOneWidget);
    expect(find.text('اختر الكلية'), findsNothing);
    expect(find.text('اختر القسم أو الجذع'), findsNothing);
    expect(find.widgetWithText(TextField, 'رقم التسجيل'), findsNothing);
    await shot(t, 'sg3_signup_teacher');
  });

  testWidgets('when the tree cannot load the screen says so instead of hiding it', (t) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    // An empty cache: the load fails and there is nothing to fall back to.
    StructureSource.setCache(UniStructure.empty);

    await t.pumpWidget(host(AuthScreen(service: _Rec())));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.text('إنشاء حساب جديد'));
    await t.pump();
    await t.tap(find.text('طالب'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));

    expect(find.text('تعذر تحميل هيكل الجامعة'), findsOneWidget);
    expect(find.text('اختر الكلية'), findsNothing);
  });
}
