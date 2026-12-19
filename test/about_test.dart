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
    expect(find.textContaining('$kVersionName'), findsOneWidget);
    expect(find.textContaining('$kBuildNumber'), findsOneWidget);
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
}
