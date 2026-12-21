import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rafiq_app/screens/manager.dart';
import 'package:rafiq_app/theme.dart';

Widget host(Widget child) => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      home: child,
    );

void main() {
  testWidgets('the manager screen keeps the teaching space and drops the other two', (t) async {
    await t.pumpWidget(host(ManagerQueueScreen(
      onTeach: () {},
      onSignOut: () async {},
    )));
    await t.pump();
    // The teacher decides these two now, not the manager.
    expect(find.byTooltip('سجل التغييرات'), findsNothing);
    expect(find.byTooltip('الامتحانات'), findsNothing);
    // Still his way into teaching, and still the structure and the queues.
    expect(find.byTooltip('مساحة التدريس'), findsOneWidget);
    expect(find.byTooltip('هيكل الجامعة'), findsOneWidget);
    expect(find.byTooltip('أستاذ كل مقياس'), findsOneWidget);
  });
}
