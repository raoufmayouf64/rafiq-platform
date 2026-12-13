import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rafiq_app/auth_service.dart';
import 'package:rafiq_app/models.dart';
import 'package:rafiq_app/screens/portal.dart';

Widget _host(Widget child) => MaterialApp(
      builder: (c, ch) => Directionality(textDirection: TextDirection.rtl, child: ch!),
      home: child,
    );

/// A source that records the joins it is asked for and hands back a fixed list,
/// so the student screen can be driven without Firestore.
class _Source extends PortalSource {
  List<ModuleCard> list;
  final List<String> joined = [];
  _Source(this.list);

  @override
  Future<PortalData?> fetch(String code, String regNo) async => null;

  @override
  Future<List<ModuleCard>> cards(Account a) async => list;

  @override
  Future<void> requestJoin(String code, String bac, String name,
          {String group = '', String first = '', String last = '', String specialty = '', String year = ''}) async =>
      joined.add('$code/$bac');
}

const _acct = Account(
  role: 'student',
  first: 'سارة',
  last: 'حداد',
  bac: '262535652800',
  specialty: 'علم الاجتماع',
  year: 'ليسانس 2',
  group: 'فوج 7',
);

CatalogEntry _entry(String id, String module, {String specialty = 'علم الاجتماع', String year = 'ليسانس 2'}) =>
    CatalogEntry(id: id, module: module, specialty: specialty, year: year, groups: const ['فوج 7'], code: 'code$id');

void main() {
  group('a claim is membership', () {
    test('his own claim makes the module joined, even with no record and no request', () {
      final st = cardStateOf(hasRecord: false, hasOwnClaim: true, request: CardState.none);
      expect(st, CardState.joined);
    });

    test('a joined module shows even when it does not fit his specialty', () {
      final st = cardStateOf(hasRecord: false, hasOwnClaim: true, request: CardState.none);
      expect(showsModule(fits: false, state: st), isTrue);
    });

    test('without a claim and without a fit, the module stays hidden', () {
      final st = cardStateOf(hasRecord: false, hasOwnClaim: false, request: CardState.none);
      expect(showsModule(fits: false, state: st), isFalse);
    });

    test('the teacher record is stronger than a claim, and a request is weaker', () {
      expect(cardStateOf(hasRecord: true, hasOwnClaim: true, request: CardState.pending), CardState.approved);
      expect(cardStateOf(hasRecord: false, hasOwnClaim: false, request: CardState.pending), CardState.pending);
      expect(cardStateOf(hasRecord: false, hasOwnClaim: false, request: CardState.rejected), CardState.rejected);
    });
  });

  testWidgets('a joined module is a card with its own label and button', (t) async {
    t.view.physicalSize = const Size(1080, 2200);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    final src = _Source([
      ModuleCard(_entry('1', 'منهجية البحث العلمي'), CardState.joined),
    ]);
    await t.pumpWidget(_host(StudentHome(source: src, account: _acct)));
    await t.pump();
    await t.pump();
    expect(find.text('منهجية البحث العلمي'), findsOneWidget);
    expect(find.text('انضممت إلى المقياس'), findsOneWidget);
    expect(find.text('عرض المقياس'), findsOneWidget);
    expect(find.text('طلب الانضمام'), findsNothing);
  });

  testWidgets('a student with no matching module joins with the code and the claim is written', (t) async {
    t.view.physicalSize = const Size(1080, 2200);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    final src = _Source([]);
    await t.pumpWidget(_host(StudentHome(source: src, account: _acct)));
    await t.pump();
    await t.pump();
    // Empty list: the way in is the code the teacher gave him.
    expect(find.text('عندي رمز مقياس'), findsOneWidget);
    await t.tap(find.text('عندي رمز مقياس'));
    await t.pumpAndSettle();
    expect(find.text('رمز المقياس'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'ABC123');
    await t.pump();
    await t.tap(find.text('انضم إلى المقياس'));
    await t.pumpAndSettle();
    expect(src.joined, ['ABC123/262535652800']);
  });
}
