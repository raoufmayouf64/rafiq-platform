import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rafiq_app/screens/about.dart';
import 'package:rafiq_app/theme.dart';
import 'package:rafiq_app/update_check.dart';

import 'screens_test.dart' show host, shot, loadFonts;

void main() {
  setUpAll(loadFonts);

  testWidgets('the developer credit, as it renders', (t) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    await t.pumpWidget(host(const AboutScreen()));
    await t.pump(const Duration(milliseconds: 900));
    // Let the asset image decode before the frame is taken.
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('مطور تطبيق'), findsOneWidget);
    expect(find.text('رؤوف معيوف'), findsOneWidget);
    await shot(t, 'dv1_about_credit');
  });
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
    expect(find.textContaining('مشروع وزاري'), findsOneWidget);
    // The three steps, in the app's own words.
    expect(find.text('كيفاش تستعمل التطبيق'), findsOneWidget);
    expect(find.text('انشر المقياس ووافق على الطلبات'), findsOneWidget);
    expect(find.text('سجّل الحصة والحضور'), findsOneWidget);
    expect(find.text('أدخل النقاط وتابع البحوث'), findsOneWidget);
    // The student's route in is a join request the teacher approves, not a code.
    expect(find.textContaining('برمز المقياس'), findsNothing);
    // The way to report a problem.
    expect(find.text('عندي مشكل'), findsOneWidget);
  });

  testWidgets('the entrance finishes quickly and does not loop', (t) async {
    await t.pumpWidget(Directionality(
      textDirection: TextDirection.rtl,
      child: MaterialApp(theme: buildTheme(), home: const AboutScreen()),
    ));
    await t.pump(const Duration(milliseconds: 1300));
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
    await t.ensureVisible(find.text('إيقاف الصوت'));
    await t.pump();
    await t.tap(find.text('إيقاف الصوت'));
    await t.pump();
    expect(stops, 1);
    expect(find.text('إيقاف الصوت'), findsNothing);
  });

  testWidgets('the problem row opens the form', (t) async {
    await t.pumpWidget(Directionality(
      textDirection: TextDirection.rtl,
      child: MaterialApp(theme: buildTheme(), home: const AboutScreen()),
    ));
    await t.pump(const Duration(milliseconds: 1400));
    await t.ensureVisible(find.text('عندي مشكل'));
    await t.pump();
    await t.tap(find.text('عندي مشكل'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('أرسل'), findsOneWidget);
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
