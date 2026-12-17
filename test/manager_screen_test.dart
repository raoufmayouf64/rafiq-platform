import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rafiq_app/models.dart';
import 'package:rafiq_app/screens/manager.dart';
import 'package:rafiq_app/store.dart';
import 'screens_test.dart' show host, loadFonts;

void main() {
  testWidgets('manager screen reads the queue from the store and writes the verdict', (t) async {
    final store = MemoryStore();
    store.verifications.add(const PendingVerification(
        uid: '2024004', name: 'يوسف بلحاج', specialty: 'علوم الإعلام والاتصال', year: 'ليسانس 3', group: 'فوج 3'));
    store.pendingTeachers.add(const PendingTeacher(uid: 't1', name: 'أ. سعاد بلقاسم', email: 's.belkacem@univ-tlemcen.dz'));

    await t.runAsync(loadFonts);
    await t.pumpWidget(host(ManagerScreen(store: store)));
    await t.pump();
    await t.pump(const Duration(milliseconds: 60));

    expect(find.text('يوسف بلحاج'), findsOneWidget);
    expect(find.text('أ. سعاد بلقاسم'), findsOneWidget);

    // Attest the student card.
    await t.tap(find.widgetWithText(FilledButton, 'قبول').first);
    await t.pump();
    await t.pump(const Duration(milliseconds: 60));
    expect(store.reviewed, contains('2024004:ok:'));
    expect(find.text('يوسف بلحاج'), findsNothing);

    // Approve the teacher sign-up.
    await t.tap(find.widgetWithText(FilledButton, 'قبول').first);
    await t.pump();
    await t.pump(const Duration(milliseconds: 60));
    expect(store.teacherDecisions, contains('t1:ok'));
    expect(find.text('أ. سعاد بلقاسم'), findsNothing);
    expect(find.text('لا يوجد أستاذ في الانتظار.'), findsOneWidget);
  });

  testWidgets('rejecting a card asks for a reason and sends it', (t) async {
    final store = MemoryStore();
    store.verifications.add(const PendingVerification(uid: '2024008', name: 'عبد الرحمان صافي'));

    await t.runAsync(loadFonts);
    await t.pumpWidget(host(ManagerScreen(store: store)));
    await t.pump();
    await t.pump(const Duration(milliseconds: 60));

    await t.tap(find.widgetWithText(OutlinedButton, 'رفض').first);
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'الصورة غير واضحة');
    await t.tap(find.widgetWithText(FilledButton, 'رفض'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 60));
    expect(store.reviewed, contains('2024008:no:الصورة غير واضحة'));
  });
}
