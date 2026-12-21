import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rafiq_app/screens/modules.dart';
import 'package:rafiq_app/store.dart';
import 'package:rafiq_app/models.dart';
import 'package:rafiq_app/app_state.dart';

import 'screens_test.dart' show host, shot, loadFonts;

/// A new teacher's «مقاييسي» starts empty, he picks a module name from the
/// platform's list, and a module another teacher holds is refused in words.
void main() {
  testWidgets('add module: empty start, the list, and the refusal', (t) async {
    t.view.physicalSize = const Size(1080, 1700);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    await t.runAsync(loadFonts);

    // 1. A brand-new account: nothing but the add button.
    final fresh = AppState(MemoryStore.empty());
    await t.runAsync(() async => Future<void>.delayed(const Duration(milliseconds: 30)));
    await t.pumpWidget(host(ChangeNotifierProvider.value(value: fresh, child: const ModulesScreen())));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('إضافة مقياس جديد'), findsOneWidget);
    expect(find.text('مقياس بدون اسم'), findsNothing);
    await shot(t, 'am4_empty');

    // 2. The sheet, with the names the platform already carries.
    final store = MemoryStore(const Snapshot(course: Course(name: 'تحليل رياضي')));
    await store.addModule(name: 'جبر خطي', specialty: 'رياضيات', level: 'ليسانس 2');
    final app = AppState(store);
    await t.runAsync(() async => Future<void>.delayed(const Duration(milliseconds: 30)));
    await t.pumpWidget(host(ChangeNotifierProvider.value(value: app, child: const ModulesScreen())));
    await t.pump(const Duration(milliseconds: 400));
    await t.tap(find.text('إضافة مقياس جديد'));
    await t.pump(const Duration(milliseconds: 600));
    await t.pump(const Duration(milliseconds: 200));
    await shot(t, 'am5_sheet_list');

    // 3. He types the name another teacher already holds, and is refused.
    await t.tap(find.byType(DropdownButtonFormField<String>).first);
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.text('إدخال يدوي…').last);
    await t.pump(const Duration(milliseconds: 300));
    await t.enterText(find.byType(TextField).first, 'تحليل رياضي');
    await t.pump(const Duration(milliseconds: 100));
    await t.tap(find.text('إضافة وفتحه'));
    await t.pump(const Duration(milliseconds: 500));
    await t.pump(const Duration(milliseconds: 200));
    expect(find.text('هذا المقياس مسجّل عند أستاذ آخر'), findsOneWidget);
    await shot(t, 'am6_refused');
  });
}
