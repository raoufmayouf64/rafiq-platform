import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rafiq_app/screens/splash.dart';

void main() {
  testWidgets('splash still shows and hands over when the welcome sound throws', (t) async {
    var calls = 0;
    WelcomeSound.play = () async {
      calls++;
      throw StateError('no audio');
    };
    addTearDown(() => WelcomeSound.play = () async {});
    await t.pumpWidget(const Directionality(
      textDirection: TextDirection.rtl,
      child: MediaQuery(
        data: MediaQueryData(),
        child: SplashGate(duration: Duration(milliseconds: 300), child: Text('home')),
      ),
    ));
    expect(calls, 1);
    expect(find.byType(SplashScreen), findsOneWidget);
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(milliseconds: 500));
    expect(find.text('home'), findsOneWidget);
  });
}
