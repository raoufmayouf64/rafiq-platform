import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rafiq_app/brand.dart';
import 'package:rafiq_app/screens/splash.dart';

final out = Platform.environment['SHOTS'];
final key = GlobalKey();

Future<void> png(WidgetTester t, String name, {double ratio = 1}) async {
  if (out == null) return;
  await t.runAsync(() async {
    final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: ratio);
    final d = await img.toByteData(format: ui.ImageByteFormat.png);
    File('$out/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(d!.buffer.asUint8List());
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final l = FontLoader('Tajawal');
    for (final f in ['Regular', 'Medium', 'Bold']) {
      l.addFont(rootBundle.load('assets/fonts/Tajawal-$f.ttf'));
    }
    await l.load();
  });

  Widget wrap(Widget c, {Color bg = Colors.transparent}) => RepaintBoundary(
        key: key,
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: MaterialApp(debugShowCheckedModeBanner: false, home: Container(color: bg, child: c)),
        ),
      );

  testWidgets('icon assets', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(1024, 1024);
    addTearDown(t.view.reset);
    // Full-bleed legacy icon.
    await t.pumpWidget(wrap(const SizedBox(width: 1024, height: 1024, child: _Bleed())));
    await png(t, 'icon_full');
    // Adaptive foreground: mark inside the 66% safe zone, transparent.
    await t.pumpWidget(wrap(SizedBox(
      width: 1024,
      height: 1024,
      child: Center(child: SizedBox(width: 640, height: 640, child: CustomPaint(painter: const LogoMarkPainter(color: Brand.teal, accent: Brand.tealLight)))),
    )));
    await png(t, 'icon_fg');
    // Adaptive background.
    await t.pumpWidget(wrap(Container(color: Colors.white)));
    await png(t, 'icon_bg');
  });

  testWidgets('splash plays and hands over', (t) async {
    t.view.devicePixelRatio = 2;
    t.view.physicalSize = const Size(720, 1440);
    addTearDown(t.view.reset);
    await t.pumpWidget(wrap(SplashGate(child: const Scaffold(body: Center(child: Text('home'))))));
    await t.runAsync(() async {
      await precacheImage(const AssetImage('assets/logo.png'), t.element(find.byType(SplashScreen)));
    });
    var elapsed = 0;
    for (final ms in [150, 450, 850, 1350, 2000]) {
      await t.pump(Duration(milliseconds: ms - elapsed));
      elapsed = ms;
      await png(t, 'splash_$ms');
    }
    expect(find.byType(SplashScreen), findsOneWidget);
    await t.pump(const Duration(milliseconds: 600));
    await t.pump(const Duration(milliseconds: 600));
    expect(find.text('home'), findsOneWidget);
    expect(find.byType(SplashScreen), findsNothing);
  });
}

class _Bleed extends StatelessWidget {
  const _Bleed();
  @override
  Widget build(BuildContext context) => Container(
        color: Colors.white,
        alignment: Alignment.center,
        child: const LogoMark(size: 720),
      );
}
