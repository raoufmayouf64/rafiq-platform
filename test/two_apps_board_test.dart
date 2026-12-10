import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rafiq_app/auth_service.dart';
import 'package:rafiq_app/screens/admin_login.dart';
import 'package:rafiq_app/screens/login.dart';
import 'package:rafiq_app/theme.dart';

/// One board that shows the two apps as he will see them: the two launcher
/// icons with their names, and the two sign-in screens side by side. Every
/// part is the real widget or the real icon asset, scaled to fit.
final key = GlobalKey();

const mainIconPath = 'android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png';
const adminIconPath = 'android/app/src/admin/res/mipmap-xxxhdpi/ic_launcher.png';

Widget _tile(String label, ui.Image icon) => Column(mainAxisSize: MainAxisSize.min, children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: RawImage(image: icon, width: 104, height: 104, fit: BoxFit.cover),
      ),
      const SizedBox(height: 10),
      Text(label,
          style: const TextStyle(
              fontFamily: 'Tajawal', fontSize: 16, fontWeight: FontWeight.w700, color: Color(0xFF0F172A))),
    ]);

Widget _screen(Widget child) => Expanded(
      child: FittedBox(child: SizedBox(width: 390, height: 844, child: child)),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final l = FontLoader('Tajawal');
    for (final f in ['Regular', 'Medium', 'Bold']) {
      l.addFont(rootBundle.load('assets/fonts/Tajawal-$f.ttf'));
    }
    await l.load();
    final ic = FontLoader('MaterialIcons')
      ..addFont(File('test/fonts/MaterialIcons-Regular.otf').readAsBytes().then((b) => ByteData.view(b.buffer)));
    await ic.load();
  });

  testWidgets('two_apps_board', (t) async {
    late ui.Image mainIcon;
    late ui.Image adminIcon;
    await t.runAsync(() async {
      mainIcon = (await (await ui.instantiateImageCodec(File(mainIconPath).readAsBytesSync())).getNextFrame()).image;
      adminIcon = (await (await ui.instantiateImageCodec(File(adminIconPath).readAsBytesSync())).getNextFrame()).image;
    });

    t.view.physicalSize = const Size(1120, 1330);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await t.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        locale: const Locale('ar'),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: ColoredBox(
            color: const Color(0xFFF5F8FA),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Text('تطبيقان على الهاتف، وقاعدة بيانات واحدة',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontFamily: 'Tajawal', fontSize: 19, fontWeight: FontWeight.w800, color: Color(0xFF0A3F52))),
                const SizedBox(height: 6),
                const Text('الأستاذ والطالب في «الرفيق»، والمدير في «الرفيق - المدير»',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontFamily: 'Tajawal', fontSize: 13.5, color: Color(0xFF64748B))),
                const SizedBox(height: 18),
                Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                  _tile('الرفيق', mainIcon),
                  _tile('الرفيق - المدير', adminIcon),
                ]),
                const SizedBox(height: 20),
                Expanded(
                  child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    _screen(AuthScreen(service: AuthService())),
                    const SizedBox(width: 14),
                    _screen(AdminLoginScreen(service: AuthService())),
                  ]),
                ),
                const SizedBox(height: 10),
                const Row(children: [
                  Expanded(
                    child: Text('دخول الأستاذ والطالب',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontFamily: 'Tajawal', fontSize: 12.5, color: Color(0xFF64748B))),
                  ),
                  SizedBox(width: 14),
                  Expanded(
                    child: Text('دخول المدير',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontFamily: 'Tajawal', fontSize: 12.5, color: Color(0xFF64748B))),
                  ),
                ]),
              ]),
            ),
          ),
        ),
      ),
    ));
    await t.pumpAndSettle();
    await t.runAsync(() async {
      await precacheImage(const AssetImage('assets/logo.png'), t.element(find.byType(MaterialApp)));
    });
    await t.pumpAndSettle();
    await t.runAsync(() async {
      final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 1.3);
      final d = await img.toByteData(format: ui.ImageByteFormat.png);
      Directory('/downloads/adminapp').createSync(recursive: true);
      File('/downloads/adminapp/two_apps_board.png').writeAsBytesSync(d!.buffer.asUint8List());
    });
  });
}
