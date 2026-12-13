import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:rafiq_app/app_state.dart';
import 'package:rafiq_app/auth_service.dart';
import 'package:rafiq_app/models.dart';
import 'package:rafiq_app/screens/more.dart';
import 'package:rafiq_app/screens/portal.dart';
import 'package:rafiq_app/screens/requests.dart';
import 'package:rafiq_app/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _host(Widget child) => MaterialApp(
      builder: (c, ch) => Directionality(textDirection: TextDirection.rtl, child: ch!),
      home: child,
    );

class _Source extends PortalSource {
  final List<ModuleCard> list;
  final List<String> requested = [];
  _Source(this.list);
  @override
  Future<PortalData?> fetch(String code, String regNo) async => null;
  @override
  Future<List<ModuleCard>> cards(Account a) async => list;
  @override
  Future<void> requestJoin(String code, String bac, String name, {String group = '', String first = '', String last = '', String specialty = '', String year = ''}) async => requested.add('$code/$bac/$group');
}

const _acct = Account(role: 'student', first: 'سارة', last: 'حداد', bac: '2024001', specialty: 'علم الاجتماع', year: 'ليسانس 2', group: 'فوج 1');
CatalogEntry _e(String id, String m) => CatalogEntry(id: id, module: m, specialty: 'علم الاجتماع', year: 'ليسانس 2', groups: const ['فوج 1'], code: 'code$id');

void main() {
  newStudentApprovalTest();
  groupMismatchApprovalTest();
  testWidgets('student home: one card per module, the code is the only way in', (t) async {
    t.view.physicalSize = const Size(1080, 2200);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    final src = _Source([
      ModuleCard(_e('1', 'منهجية البحث العلمي'), CardState.none, matched: true),
      ModuleCard(_e('2', 'علم النفس العام'), CardState.pending),
      ModuleCard(_e('3', 'الإحصاء'), CardState.approved),
    ]);
    await t.pumpWidget(_host(StudentHome(source: src, account: _acct)));
    await t.pump();
    await t.pump();
    expect(find.text('منهجية البحث العلمي'), findsOneWidget);
    expect(find.text('في انتظار موافقة الأستاذ'), findsOneWidget);
    expect(find.text('تمت الموافقة'), findsOneWidget);
    expect(find.text('الانضمام برمز المقياس'), findsOneWidget); // the card he is not in
    expect(find.text('طلب الانضمام'), findsNothing); // no request flow left
    expect(find.text('عرض نتائجي'), findsOneWidget); // approved only
    // Nothing is joined from a card by itself any more.
    expect(src.requested, isEmpty);
    await t.tap(find.text('الانضمام برمز المقياس'));
    await t.pumpAndSettle();
    expect(find.text('رمز المقياس'), findsOneWidget); // the code screen
  });

  testWidgets('student home: assigned research badge shows, then dims once the module is opened', (t) async {
    t.view.physicalSize = const Size(1080, 2200);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({});
    final src = _Source([
      ModuleCard(_e('3', 'الإحصاء'), CardState.approved, research: 'المنهج التجريبي'),
      ModuleCard(_e('4', 'علم النفس'), CardState.approved),
    ]);
    await t.pumpWidget(_host(StudentHome(source: src, account: _acct)));
    await t.pump();
    await t.pump();
    expect(find.text('عنوان بحثك وصل: المنهج التجريبي'), findsOneWidget);
    expect(find.byKey(const ValueKey('research-badge-code4')), findsNothing);
    await t.tap(find.text('عرض نتائجي').first);
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    Navigator.of(t.element(find.byType(Scaffold).first)).pop();
    await t.pumpAndSettle();
    expect(find.text('بحثك: المنهج التجريبي'), findsOneWidget);
    expect(find.textContaining('عنوان بحثك وصل'), findsNothing);
  });

  testWidgets('student home: a module that does not match still joins by code', (t) async {
    t.view.physicalSize = const Size(1080, 2200);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    final src = _Source([ModuleCard(_e('1', 'منهجية البحث العلمي'), CardState.none)]);
    await t.pumpWidget(_host(StudentHome(source: src, account: _acct)));
    await t.pump();
    await t.pump();
    expect(src.requested, isEmpty);
    expect(find.textContaining('لا يوجد مقياس يطابق تخصصك وسنتك'), findsOneWidget);
    await t.tap(find.text('الانضمام برمز المقياس'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'abc123');
    await t.pump();
    await t.tap(find.text('انضم إلى المقياس'));
    await t.pumpAndSettle();
    expect(src.requested, ['abc123/2024001/فوج 1']);
  });

  test('one module published under two codes is one card', () {
    final a = ModuleCard(
        const CatalogEntry(id: '8734mzds', module: 'مدخل الى علم المكتبات', specialty: 'علوم انسانية', year: 'ليسانس 1 - جذع مشترك', groups: ['فوج 7'], code: '8734mzds'),
        CardState.none,
        matched: true);
    final b = ModuleCard(
        const CatalogEntry(id: 'nddkp3wq', module: 'مدخل الى علم المكتبات', specialty: 'جذع مشترك علوم إنسانية', year: 'ليسانس 1', groups: [], code: 'nddkp3wq'),
        CardState.none,
        matched: true);
    final out = dedupeCards([a, b]);
    expect(out.length, 1);
    // The entry that names his groups wins when he is in neither.
    expect(out.single.entry.code, '8734mzds');
    expect(out.single.matched, isTrue);
  });

  test('the entry he already joined wins over the one with groups', () {
    final joined = ModuleCard(
        const CatalogEntry(id: 'nddkp3wq', module: 'مدخل الى علم المكتبات', specialty: 'جذع مشترك علوم إنسانية', year: 'ليسانس 1', groups: [], code: 'nddkp3wq'),
        CardState.joined);
    final withGroups = ModuleCard(
        const CatalogEntry(id: '8734mzds', module: 'مدخل الى علم المكتبات', specialty: 'علوم انسانية', year: 'ليسانس 1 - جذع مشترك', groups: ['فوج 7'], code: '8734mzds'),
        CardState.none,
        matched: true);
    final out = dedupeCards([withGroups, joined]);
    expect(out.length, 1);
    expect(out.single.entry.code, 'nddkp3wq');
    expect(out.single.state, CardState.joined);
  });

  test('the same module in another year stays its own card', () {
    final one = ModuleCard(
        const CatalogEntry(id: 'a1', module: 'مدخل الى علم المكتبات', specialty: 'علوم انسانية', year: 'ليسانس 1', groups: [], code: 'a1'),
        CardState.none,
        matched: true);
    final two = ModuleCard(
        const CatalogEntry(id: 'a2', module: 'مدخل الى علم المكتبات', specialty: 'علوم انسانية', year: 'ليسانس 2', groups: [], code: 'a2'),
        CardState.none,
        matched: true);
    expect(dedupeCards([one, two]).length, 2);
  });

  test('loose match: typed specialty and group, year is ignored', () {
    const e = CatalogEntry(id: 'a', module: 'm', specialty: 'علوم انسانية واجتماعية', year: 'ماستر1', groups: ['07', '02'], code: 'c');
    expect(e.looseMatches(specialty: 'علوم إنسانية و اجتماعية', group: 'فوج 7'), isTrue); // spaces are ignored
    expect(e.looseMatches(specialty: 'علوم إنسانية واجتماعية', group: 'فوج 7'), isTrue);
    expect(e.looseMatches(specialty: 'علوم انسانية واجتماعية', group: '2'), isTrue);
    expect(e.looseMatches(specialty: 'علوم انسانية واجتماعية', group: '5'), isFalse);
  });

  testWidgets('student home: side drawer with settings and sign out', (t) async {
    t.view.physicalSize = const Size(1080, 2200);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    var out = 0;
    await t.pumpWidget(_host(StudentHome(source: _Source(const []), account: _acct, onSignOut: () async => out++)));
    await t.pump();
    await t.pump();
    await t.tap(find.byKey(const ValueKey('student-menu')));
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('الإعدادات'), findsOneWidget);
    expect(find.text('تسجيل الخروج'), findsOneWidget);
    await t.tap(find.text('الإعدادات'));
    await t.pump(const Duration(milliseconds: 600));
    await t.pump(const Duration(milliseconds: 600));
    expect(find.byType(StudentSettingsScreen), findsOneWidget);
    expect(find.text('لون الخلفية'), findsNothing); // the background colour choice is gone
    expect(find.text('من هو الرفيق', skipOffstage: false), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pump(const Duration(milliseconds: 800));
    await t.pump(const Duration(milliseconds: 800));
    expect(find.byType(StudentSettingsScreen), findsNothing);
    expect(out, 0);
  });

  testWidgets('student home: empty state when nothing matches', (t) async {
    await t.pumpWidget(_host(StudentHome(source: _Source(const []), account: _acct)));
    await t.pump();
    await t.pump();
    expect(find.textContaining('لا توجد مقاييس لتخصصك وسنتك'), findsOneWidget);
  });

  testWidgets('teacher approves, rejects; unknown registration cannot be approved', (t) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    final store = MemoryStore(Snapshot(
      course: const Course(portalCode: 'abc12345'),
      students: const [Student(id: 's1', regNo: '2024001', firstName: 'سارة', lastName: 'حداد', group: 'فوج 1')],
      sessions: const [],
      attendance: const {},
      grades: const {},
    ));
    store.requests.addAll(const [
      JoinRequest(uid: 'u1', bac: '2024001', name: 'سارة حداد'),
      JoinRequest(uid: 'u2', bac: '9999999', name: 'غريب'),
    ]);
    final app = AppState(store);
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await t.pumpWidget(_host(ChangeNotifierProvider.value(value: app, child: const RequestsScreen())));
    await t.pump();
    await t.pump();
    expect(find.text('سارة حداد'), findsOneWidget);
    expect(find.textContaining('غير موجود في قائمة طلبتك'), findsOneWidget);
    final approveBtns = find.widgetWithText(FilledButton, 'قبول');
    expect(approveBtns, findsNWidgets(2));
    expect(t.widget<FilledButton>(approveBtns.at(1)).onPressed, isNull); // unknown reg disabled
    await t.tap(approveBtns.at(0));
    await t.pump();
    await t.pump();
    await t.pump();
    expect(store.approved, ['2024001']);
    expect(find.text('سارة حداد'), findsNothing);
    await t.tap(find.text('رفض'));
    await t.pumpAndSettle();
    await t.tap(find.text('رفض').last);
    await t.pumpAndSettle();
    expect(store.requests, isEmpty);
    expect(find.text('لا توجد طلبات في الانتظار، ولا أحد انضم برمز المقياس.'), findsOneWidget);
  });
}

void groupMismatchApprovalTest() {
  MemoryStore rowStore() => MemoryStore(Snapshot(
        course: const Course(portalCode: 'abc12345', specialty: 'علم الاجتماع', level: 'ليسانس 2'),
        students: const [Student(id: 's1', regNo: '2024001', firstName: 'سارة', lastName: 'حداد', group: 'فوج 1')],
        sessions: const [],
        attendance: const {
          's1': {'x1': AttStatus.present}
        },
        grades: const {'s1': ManualGrades(exam1: 3)},
      ));

  testWidgets('a row with another group is not moved: the teacher is told, nothing changes', (t) async {
    t.view.physicalSize = const Size(1080, 2200);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    final store = rowStore();
    store.requests.addAll(const [
      JoinRequest(uid: 'u1', bac: '2024001', name: 'سارة حداد', group: 'فوج 2', first: 'سارة', last: 'حداد'),
    ]);
    final app = AppState(store);
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await t.pumpWidget(_host(ChangeNotifierProvider.value(value: app, child: const RequestsScreen())));
    await t.pump();
    await t.pump();
    await t.tap(find.widgetWithText(FilledButton, 'قبول').first);
    for (var i = 0; i < 5; i++) {
      await t.pump();
    }
    expect(store.approved, isEmpty);
    expect(store.synced, isEmpty);
    expect(find.textContaining('وفي حسابه'), findsOneWidget);
    // his row, his attendance and his grades are untouched
    expect(app.snap.students.single.group, 'فوج 1');
    expect(app.snap.attendance['s1']!['x1'], AttStatus.present);
    expect(app.snap.grades['s1']!.exam1, 3);
  });

  testWidgets('a row with the same group is accepted and left as it is', (t) async {
    t.view.physicalSize = const Size(1080, 2200);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    final store = rowStore();
    store.requests.addAll(const [
      JoinRequest(uid: 'u1', bac: '2024001', name: 'سارة حداد', group: '1', first: 'سارة', last: 'حداد'),
    ]);
    final app = AppState(store);
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await t.pumpWidget(_host(ChangeNotifierProvider.value(value: app, child: const RequestsScreen())));
    await t.pump();
    await t.pump();
    await t.tap(find.widgetWithText(FilledButton, 'قبول').first);
    for (var i = 0; i < 5; i++) {
      await t.pump();
    }
    expect(store.approved, ['2024001']);
    expect(app.snap.students.single.group, 'فوج 1');
    expect(app.snap.grades['s1']!.exam1, 3);
  });
}

void newStudentApprovalTest() {
  testWidgets('teacher approves a new student: added to the list and published', (t) async {
    t.view.physicalSize = const Size(1080, 2200);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    final store = MemoryStore(Snapshot(
      course: const Course(portalCode: 'abc12345', specialty: 'علم الاجتماع', level: 'ليسانس 2'),
      students: const [],
      sessions: const [],
      attendance: const {},
      grades: const {},
    ));
    store.requests.addAll(const [
      JoinRequest(uid: 'u1', bac: '2024005', name: 'أمين بن علي', group: 'فوج 2', first: 'أمين', last: 'بن علي'),
      JoinRequest(uid: 'u2', bac: '2024006', name: 'ليلى مراد', group: 'فوج 1', first: 'ليلى', last: 'مراد'),
      JoinRequest(uid: 'u3', bac: '9999999', name: 'قديم'),
    ]);
    final app = AppState(store);
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await t.pumpWidget(_host(ChangeNotifierProvider.value(value: app, child: const RequestsScreen())));
    await t.pump();
    await t.pump();
    expect(find.textContaining('يُضاف إلى قائمتك'), findsNWidgets(2));
    expect(find.text('قبول الكل (2)'), findsOneWidget); // old request without a group is excluded
    await t.tap(find.text('قبول الكل (2)'));
    for (var i = 0; i < 8; i++) {
      await t.pump();
    }
    expect(store.approved, ['2024005', '2024006']);
    expect(store.synced.map((e) => e.regNo), ['2024005', '2024006']);
    expect(store.synced.first.group, 'فوج 2');
    expect(store.synced.first.specialty, 'علم الاجتماع');
  });
}

