import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rafiq_app/screens/manager.dart';
import 'package:rafiq_app/theme.dart';

final key = GlobalKey();
final shotsDir = Platform.environment['SHOTS'];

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

Future<void> openDrawer(WidgetTester t) async {
  t.state<ScaffoldState>(find.byType(Scaffold).first).openDrawer();
  await t.pump();
  await t.pump(const Duration(milliseconds: 400));
}

void main() {
  setUpAll(loadFonts);

  testWidgets('the manager screen navigates by drawer, not by a row of icons', (t) async {
    await t.pumpWidget(host(ManagerQueueScreen(
      onTeach: () {},
      onRefresh: () async {},
      onSignOut: () async {},
      onOpenReports: () {},
    )));
    await t.pump();
    await shot(t, 'mg1_manager_screen');

    // The top bar keeps the title and nothing else.
    expect(find.byTooltip('سجل التغييرات'), findsNothing);
    expect(find.byTooltip('الامتحانات'), findsNothing);
    expect(find.byTooltip('مساحة التدريس'), findsNothing);
    expect(find.byTooltip('أستاذ كل مقياس'), findsNothing);
    expect(find.byTooltip('تحديث'), findsNothing);
    expect(find.byTooltip('هيكل الجامعة'), findsNothing);

    // The drawer carries every action the manager keeps.
    await openDrawer(t);
    await shot(t, 'mg2_manager_drawer');
    for (final label in [
      'هيكل الجامعة',
      'الأساتذة',
      'الطلبة',
      'عندي مشكل',
      'تحديث',
      'الإعدادات',
      'تسجيل الخروج',
    ]) {
      expect(find.text(label), findsWidgets, reason: 'drawer is missing $label');
    }
    expect(find.text('أستاذ كل مقياس'), findsNothing);
    expect(find.text('مدير'), findsOneWidget);
    // The drawer is labels only: no hint lines under any entry.
    expect(find.text('الكلية، القسم، الشعبة، الفوج'), findsNothing);
    expect(find.text('الموافقة تفتح مساحة التدريس'), findsNothing);
    expect(find.text('تأكيد البطاقة يفتح التطبيق للطالب'), findsNothing);
  });
}
