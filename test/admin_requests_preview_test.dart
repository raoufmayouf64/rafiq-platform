import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rafiq_app/admin_store.dart';
import 'package:rafiq_app/screens/admin_requests.dart';
import 'package:rafiq_app/theme.dart';

/// Renders the new manager screen "الطلبات" (student cards, join requests) so
/// its layout can be looked at. Fixture data only.
final key = GlobalKey();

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

  Future<void> shoot(WidgetTester t, String name, Widget screen, {String? tapTab}) async {
    t.view.physicalSize = const Size(1170, 2532);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        locale: const Locale('ar'),
        home: Directionality(textDirection: TextDirection.rtl, child: screen),
      ),
    ));
    await t.pumpAndSettle();
    if (tapTab != null) {
      await t.tap(find.textContaining(tapTab).first);
      await t.pumpAndSettle();
    }
    await t.runAsync(() async {
      final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 3);
      final d = await img.toByteData(format: ui.ImageByteFormat.png);
      Directory('/downloads/adminapp').createSync(recursive: true);
      File('/downloads/adminapp/$name.png').writeAsBytesSync(d!.buffer.asUint8List());
    });
  }

  Future<MemoryAdminStore> store() async {
    final bytes = await rootBundle.load('assets/logo.png');
    final b64 = base64Encode(bytes.buffer.asUint8List());
    final s = MemoryAdminStore(uid: 'admin1');
    s.rows.addAll(const [
      AccountRow(uid: 'st1', role: 'student', name: 'أمين بوقرة', bac: '2023110450', specialty: 'علوم إنسانية واجتماعية', year: 'ليسانس 2', group: 'فوج 1'),
    ]);
    s.cards.addAll([
      CardRequest(uid: 'st1', name: 'أمين بوقرة', specialty: 'علوم إنسانية واجتماعية', year: 'ليسانس 2', group: 'فوج 1', imageB64: b64),
      CardRequest(uid: 'st2', name: 'ياسمين بن عيسى', specialty: 'تاريخ', year: 'ليسانس 1', group: 'فوج 3', imageB64: b64),
    ]);
    return s;
  }

  testWidgets('requests_cards', (t) async {
    final s = await store();
    await shoot(t, 'requests_cards', AdminRequests(store: s));
  });
}
