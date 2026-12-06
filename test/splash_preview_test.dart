import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rafiq_app/screens/splash_previews.dart';

final k = GlobalKey();

void main() {
  testWidgets('splash previews', (t) async {
    final dir = Platform.environment['SHOTS'];
    if (dir == null) return;
    await t.runAsync(() async {
      final l = FontLoader('Tajawal');
      for (final f in ['Regular', 'Medium', 'Bold']) {
        l.addFont(rootBundle.load('assets/fonts/Tajawal-$f.ttf'));
      }
      await l.load();
    });
    t.view.physicalSize = const Size(1080, 2200);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    for (final dir2 in ['A', 'B']) {
      for (final p in [0.2, 0.55, 1.0]) {
        final w = dir2 == 'A' ? SplashA(p: p) : SplashB(p: p);
        await t.pumpWidget(RepaintBoundary(key: k, child: MaterialApp(debugShowCheckedModeBanner: false, locale: const Locale('ar'), builder: (c, ch) => Directionality(textDirection: TextDirection.rtl, child: ch!), home: w)));
        await t.runAsync(() async {
          final ctx = t.element(find.byType(Scaffold));
          await precacheImage(const AssetImage('assets/logo.png'), ctx);
        });
        await t.pump();
        await t.pump();
        await t.runAsync(() async {
          final b = k.currentContext!.findRenderObject() as RenderRepaintBoundary;
          final img = await b.toImage(pixelRatio: 1);
          final d = await img.toByteData(format: ui.ImageByteFormat.png);
          File('$dir/13_splash_${dir2}_${(p * 100).round()}.png')..createSync(recursive: true)..writeAsBytesSync(d!.buffer.asUint8List());
        });
      }
    }
  });
}
