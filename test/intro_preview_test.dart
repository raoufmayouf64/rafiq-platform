import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq_app/screens/onboarding.dart';
import 'package:rafiq_app/screens/splash_art.dart';
import 'screens_test.dart' show host, shot, loadFonts;

/// Frames for the two things he sees before anything else: the splash and the
/// four onboarding pages.
void main() {
  testWidgets('splash and onboarding preview', (t) async {
    t.view.physicalSize = const Size(1080, 2200);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    await t.runAsync(loadFonts);

    await t.pumpWidget(host(const SplashA(p: 0.42)));
    await t.pump(const Duration(milliseconds: 300));
    await shot(t, 'o1_splash');

    await t.pumpWidget(host(const SplashA(p: 1.0)));
    await t.pump(const Duration(milliseconds: 300));
    await shot(t, 'o1b_splash_ready');

    await t.pumpWidget(host(OnboardingScreen(onDone: () {})));
    await t.pump(const Duration(milliseconds: 400));
    await shot(t, 'o2_onboarding');

    for (final n in [3, 4, 5]) {
      await t.tap(find.byKey(const ValueKey('onb-next')));
      await t.pump(const Duration(milliseconds: 500));
      await t.pump(const Duration(milliseconds: 500));
      await shot(t, 'o${n}_onboarding');
    }
  });
}
