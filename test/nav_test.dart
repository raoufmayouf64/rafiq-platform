import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:rafiq_app/app_state.dart';
import 'package:rafiq_app/screens/shell.dart';
import 'package:rafiq_app/store.dart';
import 'package:rafiq_app/models.dart';

void main() {
  for (final entry in ['إدارة البحوث', 'طلبات الطلبة', 'التعريف بالمقياس', 'الإعدادات']) {
    testWidgets('drawer opens $entry (provider inside home, like production)', (t) async {
      t.view.physicalSize = const Size(1080, 2200);
      t.view.devicePixelRatio = 2.75;
      addTearDown(t.view.reset);
      final app = AppState(MemoryStore(Snapshot(course: const Course(), students: const [], sessions: const [], attendance: const {}, grades: const {})));
      await t.pumpWidget(MaterialApp(
        builder: (c, ch) => Directionality(textDirection: TextDirection.rtl, child: ch!),
        home: ChangeNotifierProvider.value(value: app, child: TeacherShell(onSignOut: () async {}, email: 'a@b.dz')),
      ));
      await t.pump(const Duration(milliseconds: 200));
      await t.tap(find.byIcon(Icons.menu).first);
      await t.pump(const Duration(milliseconds: 400));
      await t.pump(const Duration(milliseconds: 400));
      await t.ensureVisible(find.text(entry));
      await t.pump(const Duration(milliseconds: 300));
      await t.tap(find.text(entry));
      await t.pump(const Duration(milliseconds: 600));
      await t.pump(const Duration(milliseconds: 600));
      expect(t.takeException(), isNull);
      expect(find.byType(Drawer), findsNothing);
    });
  }
}
