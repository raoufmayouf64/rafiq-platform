import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rafiq_app/screens/research_mgmt.dart' show softCard, kBrandGradient;
import 'package:rafiq_app/theme.dart';

final key = GlobalKey();
const kTitle = 'المنهج التجريبي في التعليم';
const kFile = 'بحث_المنهج_التجريبي.pdf';

Widget banner() => Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(10)),
      child: Row(children: [
        Icon(Icons.notifications_active_outlined, size: 16, color: AppColors.primary),
        SizedBox(width: 6),
        Expanded(child: Text('أرسل لك الأستاذ عنوان بحثك', style: TextStyle(color: AppColors.primary, fontSize: 12.5, fontWeight: FontWeight.w600))),
      ]),
    );

Widget pill(String t, Color c) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: c.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
      child: Text(t, style: TextStyle(color: c, fontSize: 12, fontWeight: FontWeight.w700)),
    );

Widget btn(String t, IconData i, {bool full = true, Color? c}) => SizedBox(
      width: full ? double.infinity : null,
      child: FilledButton.icon(
        onPressed: () {},
        icon: Icon(i, size: 18),
        label: Text(t),
        style: FilledButton.styleFrom(backgroundColor: c ?? AppColors.primary, padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
      ),
    );

Widget fileRow() => Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: const Color(0xFFF6F9FB), borderRadius: BorderRadius.circular(12)),
      child: Row(children: [
        Icon(Icons.picture_as_pdf_outlined, color: AppColors.bad),
        SizedBox(width: 8),
        Expanded(child: Text(kFile, textDirection: TextDirection.ltr, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600))),
        Text('3.2 ميغا', style: TextStyle(color: AppColors.muted, fontSize: 11.5)),
      ]),
    );

Widget box(Widget c, {Gradient? g}) => Container(
      padding: const EdgeInsets.all(14),
      decoration: g == null ? softCard(radius: 18) : BoxDecoration(gradient: g, borderRadius: BorderRadius.circular(18)),
      child: c,
    );

Widget gap([double h = 10]) => SizedBox(height: h);
Widget lbl(String t) => Padding(padding: const EdgeInsets.fromLTRB(2, 0, 2, 8), child: Text(t, style: TextStyle(color: AppColors.muted, fontSize: 11.5, fontWeight: FontWeight.w700)));
Widget markBox() => SizedBox(width: 70, child: TextField(decoration: InputDecoration(hintText: '/6', isDense: true, filled: true, fillColor: const Color(0xFFF6F9FB), border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none))));

// ---- Model C: minimal / clean list
Widget cStudent() => box(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      banner(), gap(12),
      const Text(kTitle, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)), gap(4),
      Text('التسليم: 20 ديسمبر', style: TextStyle(color: AppColors.muted, fontSize: 12.5)), gap(12),
      OutlinedButton.icon(onPressed: () {}, icon: const Icon(Icons.attach_file), label: const Text('إرفاق ملف PDF'),
          style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)))),
      gap(14), fileRow(), gap(6), Text('تم التسليم · 07/12/2026', style: TextStyle(color: AppColors.good, fontSize: 12, fontWeight: FontWeight.w700)),
    ]));
Widget cTeacher() => box(Column(children: [
      Row(children: [Expanded(child: Text('الطالب', style: TextStyle(color: AppColors.muted, fontSize: 12))), SizedBox(width: 40, child: Text('PDF', style: TextStyle(color: AppColors.muted, fontSize: 12))), SizedBox(width: 70, child: Text('النقطة', style: TextStyle(color: AppColors.muted, fontSize: 12)))]),
      const Divider(),
      for (final r in [['بن عيسى أمين', true], ['حداد سارة', true], ['مرابط يوسف', false]]) Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Row(children: [
        Expanded(child: Text(r[0] as String, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5))),
        SizedBox(width: 40, child: r[1] == true ? Icon(Icons.picture_as_pdf_outlined, color: AppColors.bad, size: 22) : Icon(Icons.remove, color: AppColors.muted)),
        markBox(),
      ])),
    ]));

// ---- Model D: gradient hero
Widget dStudent() => Container(
      decoration: softCard(radius: 20),
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(padding: const EdgeInsets.all(16), decoration: const BoxDecoration(gradient: kBrandGradient), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6), decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(10)), child: Row(children: const [Icon(Icons.notifications_active_outlined, size: 16, color: Colors.white), SizedBox(width: 6), Expanded(child: Text('أرسل لك الأستاذ عنوان بحثك', style: TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w600)))])),
          gap(12), const Text('بحثك', style: TextStyle(color: Colors.white70, fontSize: 12)),
          const Text(kTitle, style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800)),
        ])),
        Padding(padding: const EdgeInsets.all(14), child: Column(children: [
          Row(children: [pill('قيد الإنجاز', AppColors.primary), const Spacer(), Text('باقي 13 يوم', style: TextStyle(color: AppColors.muted, fontSize: 12.5))]), gap(12),
          btn('رفع البحث (PDF)', Icons.upload_file_outlined), gap(12), fileRow(),
        ])),
      ]),
    );
Widget dTeacher() => Column(children: [
      box(Row(children: [
        Container(width: 54, height: 54, alignment: Alignment.center, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 5)), child: const Text('3/4', style: TextStyle(fontWeight: FontWeight.w800, color: Colors.white))),
        const SizedBox(width: 12), const Expanded(child: Text('3 طلبة سلّموا بحثهم\nطالب واحد لم يسلّم بعد', style: TextStyle(fontWeight: FontWeight.w700, height: 1.5, color: Colors.white))),
      ]), g: kBrandGradient),
      gap(),
      for (final r in [['بن عيسى أمين', true], ['حداد سارة', true], ['مرابط يوسف', false]]) Container(margin: const EdgeInsets.only(bottom: 8), padding: const EdgeInsets.all(12), decoration: softCard(radius: 14), child: Row(children: [
        Expanded(child: Text(r[0] as String, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5))),
        r[1] == true ? IconButton.filledTonal(onPressed: () {}, icon: Icon(Icons.picture_as_pdf_outlined, color: AppColors.bad)) : Text('لم يسلّم', style: TextStyle(color: AppColors.muted, fontSize: 12.5)),
      ])),
    ]);

// ---- Model E: timeline
Widget tl(String t, String s, int st, {Widget? extra, bool last = false}) => IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Column(children: [
        Container(width: 22, height: 22, decoration: BoxDecoration(shape: BoxShape.circle, color: st == 0 ? AppColors.good : st == 1 ? AppColors.primary : Colors.white, border: Border.all(color: st == 2 ? AppColors.border : Colors.transparent)), child: st == 0 ? const Icon(Icons.check, size: 14, color: Colors.white) : null),
        if (!last) Expanded(child: Container(width: 2, color: AppColors.border)),
      ]),
      const SizedBox(width: 12),
      Expanded(child: Padding(padding: const EdgeInsets.only(bottom: 14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(t, style: TextStyle(fontWeight: FontWeight.w700, color: st == 2 ? AppColors.muted : Colors.black87)),
        Text(s, style: TextStyle(color: AppColors.muted, fontSize: 12.5)),
        if (extra != null) ...[gap(8), extra],
      ]))),
    ]));
Widget eStudent() => box(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      banner(), gap(14),
      tl('وصلك العنوان', kTitle, 0),
      tl('رفع الملف', 'PDF حتى 10 ميغا', 1, extra: btn('اختيار الملف', Icons.upload_file_outlined, full: false)),
      tl('التقييم', 'يضع الأستاذ نقطتك من 6', 2, last: true),
    ]));
Widget eTeacher() => GridView.count(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), crossAxisCount: 2, mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: 1.05, children: [
      for (final r in [['بن عيسى أمين', true], ['حداد سارة', true], ['مرابط يوسف', false], ['قاسمي ليلى', true]])
        Container(decoration: softCard(radius: 14), clipBehavior: Clip.antiAlias, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(height: 5, color: r[1] == true ? AppColors.good : AppColors.border),
          Padding(padding: const EdgeInsets.all(10), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(r[0] as String, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)), gap(4),
            Text(r[1] == true ? 'سلّم 07/12' : 'لم يسلّم', style: TextStyle(color: r[1] == true ? AppColors.good : AppColors.muted, fontSize: 12)), gap(8),
            if (r[1] == true) OutlinedButton(onPressed: () {}, style: OutlinedButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 34)), child: const Text('فتح PDF')),
          ])),
        ])),
    ]);

// ---- Model F: deadline + page preview, tabs for teacher
Widget fStudent() => box(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      banner(), gap(12),
      Row(children: [
        const Expanded(child: Text(kTitle, style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800))),
        pill('باقي 13 يوم', AppColors.warn),
      ]), gap(12),
      Container(height: 110, alignment: Alignment.center, decoration: BoxDecoration(color: const Color(0xFFF6F9FB), borderRadius: BorderRadius.circular(14)), child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        Container(width: 62, height: 84, decoration: BoxDecoration(color: Colors.white, border: Border.all(color: AppColors.border), borderRadius: BorderRadius.circular(6)), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [for (var i = 0; i < 5; i++) Container(margin: const EdgeInsets.symmetric(vertical: 3, horizontal: 8), height: 3, color: AppColors.border)])),
        const SizedBox(width: 14),
        Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [Text(kFile, textDirection: TextDirection.ltr, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)), Text('3.2 ميغا · 07/12/2026', style: TextStyle(color: AppColors.muted, fontSize: 11.5)), Text('تم التسليم ✓', style: TextStyle(color: AppColors.good, fontSize: 12, fontWeight: FontWeight.w700))]),
      ])), gap(10),
      btn('استبدال الملف', Icons.swap_horiz, c: AppColors.primary),
    ]));
Widget fTeacher() => box(Column(children: [
      Row(children: [
        Expanded(child: Container(padding: const EdgeInsets.symmetric(vertical: 9), alignment: Alignment.center, decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(12)), child: const Text('سلّموا (3)', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)))),
        const SizedBox(width: 8),
        Expanded(child: Container(padding: const EdgeInsets.symmetric(vertical: 9), alignment: Alignment.center, decoration: BoxDecoration(border: Border.all(color: AppColors.border), borderRadius: BorderRadius.circular(12)), child: Text('لم يسلّموا (1)', style: TextStyle(color: AppColors.muted, fontWeight: FontWeight.w700)))),
      ]), gap(10),
      for (final n in ['بن عيسى أمين', 'حداد سارة', 'قاسمي ليلى']) ListTile(contentPadding: EdgeInsets.zero, dense: true, leading: Icon(Icons.picture_as_pdf_outlined, color: AppColors.bad), title: Text(n, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)), subtitle: const Text('3.2 ميغا · 07/12', style: TextStyle(fontSize: 11.5)), trailing: const Icon(Icons.chevron_left)),
    ]));

// ---- Model G: compact single line + actions
Widget gStudent() => box(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      banner(), gap(12),
      Row(children: [
        Container(width: 40, height: 40, decoration: BoxDecoration(gradient: kBrandGradient, borderRadius: BorderRadius.circular(12)), child: const Icon(Icons.description_outlined, color: Colors.white)),
        const SizedBox(width: 10),
        const Expanded(child: Text(kTitle, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5))),
      ]), gap(12),
      Row(children: [
        Expanded(child: Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(border: Border.all(color: AppColors.good), borderRadius: BorderRadius.circular(12)), child: Row(children: [Icon(Icons.check_circle, color: AppColors.good, size: 18), SizedBox(width: 6), Expanded(child: Text('سُلّم 07/12', style: TextStyle(color: AppColors.good, fontWeight: FontWeight.w700, fontSize: 13)))]))),
        const SizedBox(width: 8),
        btn('رفع', Icons.upload, full: false),
      ]),
    ]));
Widget gTeacher() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      lbl('بانتظار التقييم'),
      for (final n in ['بن عيسى أمين', 'حداد سارة']) Container(margin: const EdgeInsets.only(bottom: 8), padding: const EdgeInsets.all(12), decoration: softCard(radius: 14), child: Row(children: [
        Expanded(child: Text(n, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5))),
        TextButton(onPressed: () {}, child: const Text('عرض')), const SizedBox(width: 4), markBox(),
      ])),
      lbl('لم يسلّموا'),
      Container(padding: const EdgeInsets.all(12), decoration: softCard(radius: 14), child: Row(children: [const Expanded(child: Text('مرابط يوسف', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5))), pill('لم يسلّم', AppColors.muted)])),
    ]);

Widget model(String n, String name, Widget s, Widget t) => Directionality(textDirection: TextDirection.rtl, child: Container(color: const Color(0xFFF6F9FB), padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('$n · $name', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.primary)), gap(10),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [lbl('الطالب'), s])),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [lbl('الأستاذ'), t])),
      ]),
    ])));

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
  final models = <List<dynamic>>[
    ['C', 'بسيط ونظيف', cStudent, cTeacher],
    ['D', 'غلاف متدرج', dStudent, dTeacher],
    ['E', 'مراحل عمودية', eStudent, eTeacher],
    ['F', 'معاينة الملف + تبويبات', fStudent, fTeacher],
    ['G', 'مضغوط', gStudent, gTeacher],
  ];
  for (final m in models) {
    testWidgets('model ${m[0]}', (t) async {
      t.view.physicalSize = const Size(1600, 1300);
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
      await t.pumpWidget(RepaintBoundary(key: key, child: MaterialApp(
        debugShowCheckedModeBanner: false, theme: buildTheme(), locale: const Locale('ar'),
        home: Scaffold(body: SingleChildScrollView(child: model(m[0] as String, m[1] as String, (m[2] as Widget Function())(), (m[3] as Widget Function())()))),
      )));
      await t.pump();
      await t.runAsync(() async {
        final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final img = await b.toImage(pixelRatio: 1.5);
        final d = await img.toByteData(format: ui.ImageByteFormat.png);
        File('/tmp/shots/model_${m[0]}.png').writeAsBytesSync(d!.buffer.asUint8List());
      });
    });
  }
}
