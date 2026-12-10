import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rafiq_app/app_state.dart';
import 'package:rafiq_app/models.dart';
import 'package:rafiq_app/screens/requests.dart';
import 'package:rafiq_app/store.dart';
import 'screens_test.dart' show host, shot, loadFonts;

void main() {
  testWidgets('requests preview', (t) async {
    t.view.physicalSize = const Size(1080, 2000);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    await t.runAsync(loadFonts);
    final store = MemoryStore(Snapshot(
      course: const Course(portalCode: 'abc12345', specialty: 'علوم انسانية واجتماعية', level: 'ليسانس 1'),
      students: const [Student(id: 's1', regNo: '2024001', firstName: 'سارة', lastName: 'حداد', group: 'فوج 1')],
    ));
    store.requests.addAll(const [
      JoinRequest(uid: 'u1', bac: '2024001', name: 'سارة حداد', group: 'فوج 1', specialty: 'علوم انسانية واجتماعية', year: 'سنة أولى ماستر', first: 'سارة', last: 'حداد'),
      JoinRequest(uid: 'u2', bac: '2024005', name: 'أمين بن علي', group: 'فوج 2', first: 'أمين', last: 'بن علي'),
      JoinRequest(uid: 'u3', bac: '2024006', name: 'ليلى مراد', group: 'فوج 3', first: 'ليلى', last: 'مراد'),
    ]);
    final app = AppState(store);
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await t.pumpWidget(host(ChangeNotifierProvider.value(value: app, child: const RequestsScreen())));
    await t.pump();
    await t.pump();
    await shot(t, '10_requests');
  });
}
