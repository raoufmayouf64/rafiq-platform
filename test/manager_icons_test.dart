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
  testWidgets('the manager screen shows only the manager duties', (t) async {
    await t.pumpWidget(host(ManagerQueueScreen(
      onTeach: () {},
      onRefresh: () async {},
      onSignOut: () async {},
    )));
    await t.pump();
    // The teacher decides these two now, not the manager.
    expect(find.byTooltip('سجل التغييرات'), findsNothing);
    expect(find.byTooltip('الامتحانات'), findsNothing);
    // The manager does not teach from here either.
    expect(find.byTooltip('مساحة التدريس'), findsNothing);
    // A teacher adds his own module from «مقاييسي»: the manager does not
    // assign modules to teachers.
    expect(find.byTooltip('أستاذ كل مقياس'), findsNothing);
    // What stays: the structure, the refresh, the queues and the cards.
    expect(find.byTooltip('هيكل الجامعة'), findsOneWidget);
    expect(find.byTooltip('تحديث'), findsOneWidget);
    expect(find.text('بطاقات الطلبة'), findsOneWidget);
    expect(find.text('الأساتذة في الانتظار'), findsOneWidget);
  });
}
