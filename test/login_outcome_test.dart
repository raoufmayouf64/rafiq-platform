import 'dart:io';
import 'dart:ui' as ui;

import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuthException;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rafiq_app/auth_service.dart';
import 'package:rafiq_app/models.dart';
import 'package:rafiq_app/screens/login.dart';
import 'package:rafiq_app/theme.dart';

/// A service whose sign-in can be made to fail on demand, so the screen's
/// outcome can be read without a network.
class _Svc extends FirebaseAuthService {
  _Svc() : super(listsLoader: () async => const CatalogLists());
  Object? failWith;
  Object? resetFailure;
  final resetAddresses = <String>[];

  @override
  Future<void> resetPassword(String email) async {
    resetAddresses.add(email);
    if (resetFailure != null) throw resetFailure!;
  }
  int signInCalls = 0;

  @override
  Future<void> signIn(String email, String password) async {
    signInCalls++;
    if (failWith != null) throw failWith!;
  }
}

final key = GlobalKey();
final shotsDir = Platform.environment['SHOTS'];

Future<void> shot(WidgetTester t, String name) async {
  if (shotsDir == null) return;
  await t.runAsync(() async {
    final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 2);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    File('$shotsDir/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(data!.buffer.asUint8List());
  });
}

Future<void> loadFonts() async {
  final l = FontLoader('Tajawal');
  for (final f in ['Regular', 'Medium', 'Bold']) {
    l.addFont(rootBundle.load('assets/fonts/Tajawal-$f.ttf'));
  }
  await l.load();
  final ic = FontLoader('MaterialIcons')
    ..addFont(File('test/fonts/MaterialIcons-Regular.otf').readAsBytes().then((b) => ByteData.view(b.buffer)));
  await ic.load();
}

Widget host(Widget child) => RepaintBoundary(
      key: key,
      child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
        home: child,
      ),
    );

Future<void> press(WidgetTester t, String email, String pass) async {
  final fields = find.byType(TextField);
  await t.enterText(fields.at(0), email);
  await t.enterText(fields.at(1), pass);
  await t.tap(find.text('دخول'));
  await t.pump();
  await t.pump(const Duration(milliseconds: 200));
}

void main() {
  setUpAll(loadFonts);

  setUp(() {
    pendingSignIn.value = null;
    loginRefusal.value = null;
  });

  testWidgets('the login card offers no role choice', (t) async {
    await t.pumpWidget(host(AuthScreen(service: _Svc())));
    await t.pump();
    expect(find.text('أستاذ'), findsNothing);
    expect(find.text('طالب'), findsNothing);
    expect(find.text('دخول'), findsOneWidget);
    expect(find.text('نسيت كلمة السر؟'), findsOneWidget);
    expect(find.text('إنشاء حساب جديد'), findsOneWidget);
    await shot(t, 'lg1_login_clean');
  });

  testWidgets('Firebase forgot-password opens a one-field screen and sends only the address', (t) async {
    await t.binding.setSurfaceSize(const Size(390, 760));
    addTearDown(() => t.binding.setSurfaceSize(null));
    final svc = _Svc();
    await t.pumpWidget(host(AuthScreen(service: svc)));
    await t.pump();
    await t.tap(find.text('نسيت كلمة السر؟'));
    await t.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('البريد الإلكتروني'), findsOneWidget);
    expect(find.text('كلمة السر'), findsNothing);
    expect(find.text('إرسال الرابط'), findsOneWidget);
    expect(svc.resetAddresses, isEmpty);
    await shot(t, 'rafiq-firebase-reset-email');
    await t.tap(find.text('إرسال الرابط'));
    await t.pumpAndSettle();
    expect(svc.resetAddresses, isEmpty);
    expect(find.text('أدخل بريداً إلكترونياً صحيحاً.'), findsOneWidget);
    await t.enterText(find.byType(TextField), ' Student@Example.invalid ');
    await t.tap(find.text('إرسال الرابط'));
    await t.pumpAndSettle();
    expect(svc.resetAddresses, ['student@example.invalid']);
    expect(find.text('إذا كان البريد مسجّلاً، سيصلك رابط إعادة التعيين.'), findsOneWidget);
    await shot(t, 'rafiq-firebase-reset-confirmation');
    await t.tap(find.text('إرسال الرابط'), warnIfMissed: false);
    await t.pumpAndSettle();
    expect(svc.resetAddresses, hasLength(1));
  });

  testWidgets('Firebase reset does not reveal whether an address is registered', (t) async {
    final svc = _Svc()..resetFailure = FirebaseAuthException(code: 'user-not-found');
    await t.pumpWidget(host(ResetEmailScreen(service: svc, initialEmail: 'nobody@example.invalid')));
    await t.pump();
    await t.tap(find.text('إرسال الرابط'));
    await t.pumpAndSettle();
    expect(find.text('إذا كان البريد مسجّلاً، سيصلك رابط إعادة التعيين.'), findsOneWidget);
    expect(find.text('البريد أو كلمة السر غير صحيحة.'), findsNothing);
  });

  testWidgets('the gate\'s refusal is the first line the login screen shows', (t) async {
    loginRefusal.value = 'هذا حساب طالب — بدّل الدور إلى طالب، ومن بعد سجّل الدخول.';
    await t.pumpWidget(host(AuthScreen(service: _Svc())));
    await t.pump();
    expect(find.textContaining('هذا حساب طالب'), findsOneWidget);
    await shot(t, 'rl1_role_refused');
    // Taken once: the next login screen does not repeat a line already read.
    expect(loginRefusal.value, isNull);
  });

  testWidgets('a wrong password answers with its own line, never silence', (t) async {
    final svc = _Svc()..failWith = Exception('Invalid login credentials');
    await t.pumpWidget(host(AuthScreen(service: svc)));
    await t.pump();
    await press(t, 'student@univ-msila.dz', 'wrongpass');
    expect(svc.signInCalls, 1);
    expect(find.textContaining('كلمة السر غالطة'), findsOneWidget);
    await shot(t, 'rl2_wrong_password');
    expect(find.text('دخول'), findsOneWidget);
  });

  testWidgets('an address that is not an email answers on the spot', (t) async {
    final svc = _Svc();
    await t.pumpWidget(host(AuthScreen(service: svc)));
    await t.pump();
    await press(t, 'student', 'pass');
    expect(svc.signInCalls, 0);
    expect(find.textContaining('بريداً إلكترونياً صحيحاً'), findsOneWidget);
  });

  testWidgets('an empty password answers instead of doing nothing', (t) async {
    final svc = _Svc();
    await t.pumpWidget(host(AuthScreen(service: svc)));
    await t.pump();
    await press(t, 'student@univ-msila.dz', '');
    expect(svc.signInCalls, 0);
    expect(find.textContaining('أدخل كلمة السر'), findsOneWidget);
  });

  testWidgets('a press hands the typed address to the gate, and no role', (t) async {
    final svc = _Svc();
    await t.pumpWidget(host(AuthScreen(service: svc)));
    await t.pump();
    await press(t, 'prof@univ-msila.dz', 'longenough1');
    expect(pendingSignIn.value, isNotNull);
    expect(pendingSignIn.value!.email, 'prof@univ-msila.dz');
  });
}
