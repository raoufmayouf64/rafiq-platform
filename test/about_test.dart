import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rafiq_app/screens/about.dart';
import 'package:rafiq_app/theme.dart';
import 'package:rafiq_app/update_check.dart';

void main() {
  testWidgets('about shows the name, the build and the explanation', (t) async {
    await t.pumpWidget(Directionality(
      textDirection: TextDirection.rtl,
      child: MaterialApp(theme: buildTheme(), home: const AboutScreen()),
    ));
    await t.pump(const Duration(milliseconds: 700));
    expect(find.text('الرفيق'), findsOneWidget);
    expect(find.textContaining(kVersionName), findsOneWidget);
    expect(find.textContaining(kBuildNumber.toString()), findsOneWidget);
    // The wording he had in settings, kept word for word.
    expect(find.textContaining('الرفيق منصة تساعد الأستاذ على تسيير مقياسه'), findsOneWidget);
    expect(find.text('جامعة محمد بوضياف – المسيلة'), findsOneWidget);
  });

  testWidgets('the entrance finishes quickly and does not loop', (t) async {
    await t.pumpWidget(Directionality(
      textDirection: TextDirection.rtl,
      child: MaterialApp(theme: buildTheme(), home: const AboutScreen()),
    ));
    await t.pump(const Duration(milliseconds: 800));
    // Nothing is left animating: the tree settles without more frames.
    expect(t.hasRunningAnimations, isFalse);
  });

  testWidgets('the voice-over starts on open and can be stopped', (t) async {
    var stops = 0;
    AboutVoice.start = () async => () => stops++;
    addTearDown(() => AboutVoice.start = () async => null);
    await t.pumpWidget(Directionality(
      textDirection: TextDirection.rtl,
      child: MaterialApp(theme: buildTheme(), home: const AboutScreen()),
    ));
    await t.pump(const Duration(milliseconds: 50));
    expect(find.text('إيقاف الصوت'), findsOneWidget);
    await t.tap(find.text('إيقاف الصوت'));
    await t.pump();
    expect(stops, 1);
    expect(find.text('إيقاف الصوت'), findsNothing);
  });

  testWidgets('leaving the screen stops the voice-over', (t) async {
    var stops = 0;
    AboutVoice.start = () async => () => stops++;
    addTearDown(() => AboutVoice.start = () async => null);
    await t.pumpWidget(Directionality(
      textDirection: TextDirection.rtl,
      child: MaterialApp(theme: buildTheme(), home: const AboutScreen()),
    ));
    await t.pump(const Duration(milliseconds: 50));
    // Replace the screen: the old one is disposed, so the sound must stop.
    await t.pumpWidget(const Directionality(
      textDirection: TextDirection.rtl,
      child: MaterialApp(home: SizedBox()),
    ));
    await t.pump(const Duration(milliseconds: 50));
    expect(stops, 1);
  });
}
