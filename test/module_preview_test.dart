import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rafiq_app/screens/research_mgmt.dart' show softCard;
import 'package:rafiq_app/theme.dart';

final key = GlobalKey();
Widget gap([double h = 10]) => SizedBox(height: h);

Widget avatar() => Container(width: 56, height: 56, alignment: Alignment.center,
    decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [Color(0xFF06639E), Color(0xFF1AB5A0)])),
    child: const Text('M', style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800)));

Widget moduleRow(String name, String sub, bool on) => Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(color: on ? AppColors.primary.withValues(alpha: 0.08) : Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: on ? AppColors.primary : AppColors.border)),
      child: Row(children: [
        Icon(on ? Icons.radio_button_checked : Icons.radio_button_off, size: 20, color: on ? AppColors.primary : AppColors.muted),
        const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(name, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: on ? AppColors.primary : AppColors.text)),
          Text(sub, style: TextStyle(color: AppColors.muted, fontSize: 11.5)),
        ])),
      ]),
    );

Widget navTile(IconData i, String t, {bool sel = false}) => Container(
      margin: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(color: sel ? AppColors.primary.withValues(alpha: 0.08) : null, borderRadius: BorderRadius.circular(10)),
      child: ListTile(dense: true, leading: Icon(i, color: sel ? AppColors.primary : AppColors.muted), title: Text(t, style: TextStyle(fontWeight: sel ? FontWeight.w700 : FontWeight.w500, color: sel ? AppColors.primary : AppColors.text))),
    );

// 1: drawer, switcher closed
Widget drawerClosed() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(padding: const EdgeInsets.fromLTRB(16, 40, 16, 12), decoration: BoxDecoration(color: Colors.white, border: Border(bottom: BorderSide(color: AppColors.border))), child: Column(children: [
        Row(children: [avatar(), const SizedBox(width: 12), const Expanded(child: Text('mayouf@univ-oran.dz', textDirection: TextDirection.ltr, style: TextStyle(fontSize: 13.5)))]),
        gap(12),
        Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10), decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(12)), child: Row(children: [
          Icon(Icons.menu_book_outlined, color: AppColors.primary, size: 20), const SizedBox(width: 8),
          Expanded(child: Text('منهجية البحث العلمي', style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w800, fontSize: 14))),
          Icon(Icons.unfold_more, color: AppColors.primary),
        ])),
      ])),
      gap(8),
      navTile(Icons.dashboard_outlined, 'الرئيسية', sel: true), navTile(Icons.groups_outlined, 'الطلبة'), navTile(Icons.fact_check_outlined, 'الحضور'), navTile(Icons.grade_outlined, 'النقاط'),
      const Divider(),
      navTile(Icons.assignment_outlined, 'إدارة البحوث'), navTile(Icons.how_to_reg_outlined, 'طلبات الطلبة'), navTile(Icons.menu_book_outlined, 'مقاييسي'), navTile(Icons.settings_outlined, 'الإعدادات'),
    ]);

// 2: switcher open
Widget drawerOpen() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(padding: const EdgeInsets.fromLTRB(16, 40, 16, 12), decoration: BoxDecoration(color: Colors.white, border: Border(bottom: BorderSide(color: AppColors.border))), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [avatar(), const SizedBox(width: 12), const Expanded(child: Text('mayouf@univ-oran.dz', textDirection: TextDirection.ltr, style: TextStyle(fontSize: 13.5)))]),
        gap(12),
        Padding(padding: EdgeInsets.only(bottom: 6), child: Text('اختر المقياس', style: TextStyle(color: AppColors.muted, fontSize: 11.5, fontWeight: FontWeight.w700))),
        moduleRow('منهجية البحث العلمي', 'ليسانس 2 · علوم التربية · 12 طالب', true),
        moduleRow('علم النفس التربوي', 'ليسانس 3 · علوم التربية · 18 طالب', false),
        OutlinedButton.icon(onPressed: () {}, icon: const Icon(Icons.add), label: const Text('إضافة مقياس'), style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 11), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)))),
      ])),
      gap(8),
      navTile(Icons.dashboard_outlined, 'الرئيسية', sel: true), navTile(Icons.groups_outlined, 'الطلبة'), navTile(Icons.fact_check_outlined, 'الحضور'),
    ]);

// 3: my modules screen
Widget modulesScreen() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(padding: const EdgeInsets.fromLTRB(16, 40, 16, 14), color: Colors.white, child: Row(children: [const Icon(Icons.arrow_forward), const SizedBox(width: 12), const Text('مقاييسي', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800))])),
      Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final m in [['منهجية البحث العلمي', 'ليسانس 2 · علوم التربية', '12', 'k7m2xq4p', true], ['علم النفس التربوي', 'ليسانس 3 · علوم التربية', '18', 'p9d4wz1c', false]])
          Container(margin: const EdgeInsets.only(bottom: 12), padding: const EdgeInsets.all(14), decoration: softCard(radius: 18).copyWith(border: Border.all(color: m[4] == true ? AppColors.primary : AppColors.border, width: m[4] == true ? 1.6 : 1)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(m[0] as String, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800))),
              if (m[4] == true) Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(20)), child: const Text('المقياس الحالي', style: TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w700))),
            ]),
            gap(4), Text(m[1] as String, style: TextStyle(color: AppColors.muted, fontSize: 12.5)), gap(10),
            Row(children: [
              Icon(Icons.groups_outlined, size: 18, color: AppColors.muted), const SizedBox(width: 4), Text('${m[2]} طالب', style: const TextStyle(fontSize: 12.5)),
              const SizedBox(width: 16), Icon(Icons.vpn_key_outlined, size: 18, color: AppColors.muted), const SizedBox(width: 4), Text(m[3] as String, textDirection: TextDirection.ltr, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
              const Spacer(),
              if (m[4] != true) FilledButton(onPressed: () {}, style: FilledButton.styleFrom(minimumSize: const Size(0, 36), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))), child: const Text('التبديل إليه')),
            ]),
          ])),
        FilledButton.icon(onPressed: () {}, icon: const Icon(Icons.add), label: const Text('إضافة مقياس جديد'), style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)))),
        gap(10),
        Text('لكل مقياس طلبته وحضوره ونقاطه وبحوثه ورمز بوابته. التبديل لا يحذف شيئاً.', textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted, fontSize: 12)),
      ])),
    ]);

// 4: add module sheet
Widget addSheet() => Stack(children: [
      Opacity(opacity: 0.35, child: modulesScreen()),
      Positioned(left: 0, right: 0, bottom: 0, child: Container(padding: const EdgeInsets.all(18), decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(24))), child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('إضافة مقياس جديد', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)), gap(12),
        for (final l in ['اسم المقياس', 'التخصص', 'المستوى / السنة']) Padding(padding: const EdgeInsets.only(bottom: 10), child: TextField(decoration: InputDecoration(labelText: l, filled: true, fillColor: const Color(0xFFF6F9FB), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none)))),
        FilledButton(onPressed: () {}, style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))), child: const Text('إضافة وفتحه')),
        gap(4), Text('بعدها تضيف طلبته وتنشره بنفس طريقة المقياس الأول.', textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted, fontSize: 12)),
      ]))),
    ]);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final l = FontLoader('Tajawal');
    for (final f in ['Regular', 'Medium', 'Bold']) {
      l.addFont(rootBundle.load('assets/fonts/Tajawal-$f.ttf'));
    }
    await l.load();
    final ic = FontLoader('MaterialIcons')..addFont(File('test/fonts/MaterialIcons-Regular.otf').readAsBytes().then((b) => ByteData.view(b.buffer)));
    await ic.load();
  });
  final shots = <List<dynamic>>[
    ['m1_drawer', drawerClosed],
    ['m2_switcher', drawerOpen],
    ['m3_my_modules', modulesScreen],
    ['m4_add_module', addSheet],
  ];
  for (final m in shots) {
    testWidgets('${m[0]}', (t) async {
      t.view.physicalSize = const Size(786, 1500);
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
      await t.pumpWidget(RepaintBoundary(key: key, child: MaterialApp(
        debugShowCheckedModeBanner: false, theme: buildTheme(), locale: const Locale('ar'),
        home: Directionality(textDirection: TextDirection.rtl, child: Scaffold(backgroundColor: const Color(0xFFF6F9FB), body: (m[1] as Widget Function())())),
      )));
      await t.pump();
      await t.runAsync(() async {
        final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final img = await b.toImage(pixelRatio: 1.5);
        final d = await img.toByteData(format: ui.ImageByteFormat.png);
        File('/tmp/shots/${m[0]}.png').writeAsBytesSync(d!.buffer.asUint8List());
      });
    });
  }
}
