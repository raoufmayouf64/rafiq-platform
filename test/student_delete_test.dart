import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:rafiq_app/app_state.dart';
import 'package:rafiq_app/models.dart';
import 'package:rafiq_app/screens/students.dart';
import 'package:rafiq_app/store.dart';

void main() {
  testWidgets('students list: trash button asks first, cancel keeps, confirm removes', (t) async {
    t.view.physicalSize = const Size(1080, 2200);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    final store = MemoryStore(Snapshot(
        course: const Course(),
        students: const [Student(id: 's1', regNo: '1', lastName: 'Aa', firstName: 'Bb', group: 'G1')],
        sessions: const [],
        attendance: const {},
        grades: const {}));
    final app = AppState(store);
    await t.pumpWidget(MaterialApp(
      builder: (c, ch) => Directionality(textDirection: TextDirection.rtl, child: ch!),
      home: ChangeNotifierProvider.value(value: app, child: const Scaffold(body: StudentsScreen())),
    ));
    await t.pump(const Duration(milliseconds: 300));
    // The roster now opens on the group cards: open the student's group first.
    expect(find.textContaining('Aa'), findsNothing);
    await t.tap(find.text('G1'));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('Aa'), findsOneWidget);
    await t.tap(find.byIcon(Icons.delete_outline));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('مع حضوره ونقاطه'), findsOneWidget);
    await t.tap(find.text('إلغاء'));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('Aa'), findsOneWidget);
    await t.tap(find.byIcon(Icons.delete_outline));
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.text('حذف'));
    await t.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('Aa'), findsNothing);
  });
}
