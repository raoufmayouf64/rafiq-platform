import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rafiq_app/screens/onboarding.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('onboarding: next through 4 pages, then shows child once', (t) async {
    SharedPreferences.setMockInitialValues({});
    t.view.physicalSize = const Size(1080, 2200);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      builder: (c, ch) => Directionality(textDirection: TextDirection.rtl, child: ch!),
      home: OnboardingGate(signedIn: () => false, child: const Scaffold(body: Text('login'))),
    ));
    await t.runAsync(() => Future.delayed(const Duration(milliseconds: 50)));
    await t.pump();
    expect(find.text('الحضور بلمسة'), findsOneWidget);
    for (var i = 0; i < 3; i++) {
      await t.tap(find.byKey(const ValueKey('onb-next')));
      await t.pump(const Duration(milliseconds: 500));
      await t.pump(const Duration(milliseconds: 500));
    }
    expect(find.text('كل جديد يصلك'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('onb-next')));
    await t.runAsync(() => Future.delayed(const Duration(milliseconds: 50)));
    await t.pump();
    expect(find.text('login'), findsOneWidget);
    // Second launch skips the intro.
    await t.pumpWidget(MaterialApp(
      home: OnboardingGate(signedIn: () => false, child: const Scaffold(body: Text('login'))),
    ));
    await t.runAsync(() => Future.delayed(const Duration(milliseconds: 50)));
    await t.pump();
    expect(find.text('login'), findsOneWidget);
  });
}
