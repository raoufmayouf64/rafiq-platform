import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:rafiq_app/auth_service.dart';
import 'package:rafiq_app/screens/verify_card.dart';

class _Svc extends FirebaseAuthService {
  int signs = 0;
  @override
  Future<void> signOut() async => signs++;
}

const _acct = Account(
  role: 'student',
  first: 'عبد رؤوف',
  last: 'معيوف',
  bac: '35614219',
  specialty: 'علوم انسانية واجتماعية',
  year: 'ليسانس 2',
  group: 'فوج 1',
);

Uint8List _jpeg() {
  final im = img.Image(width: 300, height: 190);
  img.fill(im, color: img.ColorRgb8(240, 240, 235));
  return Uint8List.fromList(img.encodeJpg(im, quality: 80));
}

Widget _host(Widget child) => MaterialApp(
      builder: (c, ch) => Directionality(textDirection: TextDirection.rtl, child: ch!),
      home: child,
    );

void main() {
  Future<void> size(WidgetTester t) async {
    t.view.physicalSize = const Size(1080, 2200);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
  }

  testWidgets('form shows the typed identity and the privacy note', (t) async {
    await size(t);
    await t.pumpWidget(_host(VerifyCardScreen(
      service: _Svc(),
      uid: 'u1',
      account: _acct,
      stream: const Stream.empty(),
    )));
    await t.pump();
    expect(find.text('إثبات الهوية'), findsOneWidget);
    expect(find.text('عبد رؤوف معيوف'), findsOneWidget);
    expect(find.text('علوم انسانية واجتماعية'), findsOneWidget);
    expect(find.text('تصوير البطاقة'), findsOneWidget);
    expect(find.text('اختيار صورة من المعرض'), findsOneWidget);
    expect(find.textContaining('لا تُرسل إلى أي طرف آخر'), findsOneWidget);
  });

  testWidgets('a picked photo is previewed and sent', (t) async {
    await size(t);
    Uint8List? sent;
    await t.pumpWidget(_host(VerifyCardScreen(
      service: _Svc(),
      uid: 'u1',
      account: _acct,
      stream: const Stream.empty(),
      pick: (camera) async => _jpeg(),
      submit: (jpeg) async => sent = jpeg,
    )));
    await t.pump();
    await t.tap(find.text('تصوير البطاقة'));
    await t.pump();
    await t.pump();
    expect(find.text('إرسال إلى الإدارة'), findsOneWidget);
    expect(find.textContaining('ك.ب'), findsOneWidget);
    await t.tap(find.text('إرسال إلى الإدارة'));
    await t.pump();
    await t.pump();
    expect(sent, isNotNull);
    expect(sent!.length, greaterThan(500));
  });

  testWidgets('a cancelled pick changes nothing', (t) async {
    await size(t);
    await t.pumpWidget(_host(VerifyCardScreen(
      service: _Svc(),
      uid: 'u1',
      account: _acct,
      stream: const Stream.empty(),
      pick: (camera) async => null,
    )));
    await t.pump();
    await t.tap(find.text('تصوير البطاقة'));
    await t.pump();
    await t.pump();
    expect(find.text('تصوير البطاقة'), findsOneWidget);
    expect(find.text('إرسال إلى الإدارة'), findsNothing);
  });

  testWidgets('an unreadable file shows a message', (t) async {
    await size(t);
    await t.pumpWidget(_host(VerifyCardScreen(
      service: _Svc(),
      uid: 'u1',
      account: _acct,
      stream: const Stream.empty(),
      pick: (camera) async => Uint8List.fromList([9, 9, 9]),
    )));
    await t.pump();
    await t.tap(find.text('تصوير البطاقة'));
    await t.pump();
    await t.pump();
    expect(find.textContaining('تعذر استخدام هذه الصورة'), findsOneWidget);
  });

  testWidgets('pending shows the waiting screen', (t) async {
    await size(t);
    await t.pumpWidget(_host(VerifyCardScreen(
      service: _Svc(),
      uid: 'u1',
      account: _acct,
      stream: Stream.value(const VerificationState('pending')),
    )));
    await t.pump();
    await t.pump();
    expect(find.text('حسابك بانتظار التوثيق'), findsOneWidget);
    expect(find.text('تصوير البطاقة'), findsNothing);
  });

  testWidgets('a rejection shows the teacher reason and lets him retry', (t) async {
    await size(t);
    await t.pumpWidget(_host(VerifyCardScreen(
      service: _Svc(),
      uid: 'u1',
      account: _acct,
      stream: Stream.value(const VerificationState('rejected', 'الصورة غير واضحة')),
    )));
    await t.pump();
    await t.pump();
    expect(find.textContaining('الصورة غير واضحة'), findsOneWidget);
    expect(find.text('تصوير البطاقة'), findsOneWidget);
  });

  testWidgets('sign out is offered', (t) async {
    await size(t);
    final s = _Svc();
    await t.pumpWidget(_host(VerifyCardScreen(service: s, uid: 'u1', account: _acct, stream: const Stream.empty())));
    await t.pump();
    await t.tap(find.text('تسجيل الخروج'));
    await t.pump();
    expect(s.signs, 1);
  });
}
