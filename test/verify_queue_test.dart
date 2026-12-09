import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:rafiq_app/app_state.dart';
import 'package:rafiq_app/models.dart';
import 'package:rafiq_app/screens/verify_queue.dart';
import 'package:rafiq_app/store.dart';

String _b64() {
  final im = img.Image(width: 120, height: 76);
  img.fill(im, color: img.ColorRgb8(200, 220, 235));
  return base64Encode(img.encodeJpg(im, quality: 70));
}

MemoryStore _store() => MemoryStore(Snapshot(
      course: const Course(),
      students: const [],
      sessions: const [],
      attendance: const {},
      grades: const {},
    ));

Widget _host(Widget child) => MaterialApp(
      builder: (c, ch) => Directionality(textDirection: TextDirection.rtl, child: ch!),
      home: child,
    );

void main() {
  Future<void> size(WidgetTester t) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
  }

  Future<MemoryStore> show(WidgetTester t) async {
    final store = _store();
    store.verifications.addAll([
      PendingVerification(uid: 'u1', name: 'عبد رؤوف معيوف', specialty: 'علوم انسانية واجتماعية', year: 'ليسانس 2', group: '1', imageB64: _b64()),
    ]);
    final app = AppState(store);
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await t.pumpWidget(_host(ChangeNotifierProvider.value(value: app, child: const VerifyQueueScreen())));
    await t.pump();
    await t.pump();
    return store;
  }

  testWidgets('queue shows the student, his details and his card', (t) async {
    await size(t);
    await show(t);
    expect(find.text('توثيق الطلبة'), findsOneWidget);
    expect(find.text('عبد رؤوف معيوف'), findsOneWidget);
    expect(find.textContaining('علوم انسانية واجتماعية'), findsOneWidget);
    expect(find.textContaining('فوج 1'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'قبول'), findsOneWidget);
  });

  testWidgets('accept marks the student verified', (t) async {
    await size(t);
    final store = await show(t);
    await t.tap(find.widgetWithText(FilledButton, 'قبول'));
    await t.pump();
    await t.pump();
    expect(store.reviewed, ['u1:ok:']);
    expect(find.textContaining('لا توجد بطاقات'), findsOneWidget);
  });

  testWidgets('reject sends the optional reason', (t) async {
    await size(t);
    final store = await show(t);
    await t.tap(find.widgetWithText(OutlinedButton, 'رفض'));
    await t.pumpAndSettle();
    expect(find.textContaining('رفض صورة'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'الصورة غير واضحة');
    await t.tap(find.text('رفض').last);
    await t.pumpAndSettle();
    expect(store.reviewed, ['u1:no:الصورة غير واضحة']);
  });

  testWidgets('reject can be cancelled', (t) async {
    await size(t);
    final store = await show(t);
    await t.tap(find.widgetWithText(OutlinedButton, 'رفض'));
    await t.pumpAndSettle();
    await t.tap(find.text('إلغاء'));
    await t.pumpAndSettle();
    expect(store.reviewed, isEmpty);
    expect(find.text('عبد رؤوف معيوف'), findsOneWidget);
  });

  testWidgets('empty queue says so', (t) async {
    await size(t);
    final store = _store();
    final app = AppState(store);
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await t.pumpWidget(_host(ChangeNotifierProvider.value(value: app, child: const VerifyQueueScreen())));
    await t.pump();
    await t.pump();
    expect(find.textContaining('لا توجد بطاقات'), findsOneWidget);
  });
}
