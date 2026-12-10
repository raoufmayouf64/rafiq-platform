import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rafiq_app/screens/research_mgmt.dart' show softCard, kBrandGradient;
import 'package:rafiq_app/theme.dart';

final key = GlobalKey();
Widget host(Widget c) => RepaintBoundary(
    key: key,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      locale: const Locale('ar'),
      builder: (_, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      home: Scaffold(backgroundColor: const Color(0xFFF6F9FB), body: Padding(padding: const EdgeInsets.all(16), child: SingleChildScrollView(child: c))),
    ));

Widget head(String title, {String pill = 'قيد الإنجاز'}) => Row(children: [
      Container(
        width: 44, height: 44,
        decoration: BoxDecoration(gradient: kBrandGradient, borderRadius: BorderRadius.circular(14)),
        child: const Icon(Icons.menu_book_outlined, color: Colors.white),
      ),
      const SizedBox(width: 12),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('بحثك', style: TextStyle(color: AppColors.muted, fontSize: 12)),
        Text(title, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
      ])),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(20)),
        child: Text(pill, style: TextStyle(color: AppColors.primary, fontSize: 12, fontWeight: FontWeight.w700)),
      ),
    ]);

Widget steps(int at) => Row(children: [
      for (var i = 0; i < 3; i++) ...[
        Expanded(child: Column(children: [
          Container(
            width: 26, height: 26, alignment: Alignment.center,
            decoration: BoxDecoration(shape: BoxShape.circle, color: i <= at ? AppColors.primary : Colors.white, border: Border.all(color: i <= at ? AppColors.primary : AppColors.border)),
            child: i < at ? const Icon(Icons.check, size: 16, color: Colors.white) : Text('${i + 1}', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: i <= at ? Colors.white : AppColors.muted)),
          ),
          const SizedBox(height: 4),
          Text(['العنوان', 'رفع الملف', 'التقييم'][i], style: TextStyle(fontSize: 11.5, color: i <= at ? AppColors.primary : AppColors.muted, fontWeight: FontWeight.w600)),
        ])),
      ],
    ]);

Widget drop() => Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 22),
      decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.05), borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.primary.withValues(alpha: 0.4), width: 1.4)),
      child: Column(children: [
        Icon(Icons.cloud_upload_outlined, size: 36, color: AppColors.primary),
        SizedBox(height: 8),
        Text('اضغط لاختيار ملف البحث', style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700)),
        SizedBox(height: 4),
        Text('PDF فقط · حتى 10 ميغا · الأستاذ وحده يراه', style: TextStyle(color: AppColors.muted, fontSize: 12)),
      ]),
    );

Widget done({bool locked = false}) => Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: AppColors.good.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(16)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.verified_outlined, color: AppColors.good),
          const SizedBox(width: 8),
          Expanded(child: Text('وصل بحثك إلى الأستاذ', style: TextStyle(color: AppColors.good, fontWeight: FontWeight.w700))),
          Text('07/12/2026', style: TextStyle(color: AppColors.muted, fontSize: 12)),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Icon(Icons.picture_as_pdf_outlined, color: AppColors.bad),
          const SizedBox(width: 8),
          const Expanded(child: Text('بحث_المنهج_التجريبي.pdf', textDirection: TextDirection.ltr, style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13))),
          Text('3.2 ميغا', style: TextStyle(color: AppColors.muted, fontSize: 12)),
        ]),
        const SizedBox(height: 8),
        Text('تقدر تستبدل الملف حتى يقيّمه الأستاذ', style: TextStyle(color: AppColors.muted, fontSize: 12)),
      ]),
    );

Widget card(Widget top, int at, Widget bottom) => Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: softCard(radius: 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [top, const SizedBox(height: 16), steps(at), const SizedBox(height: 16), bottom]),
    );

Widget teacherRow(String name, String sub, {required bool has, bool open = false}) => Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: softCard(radius: 16),
      child: Column(children: [
        Row(children: [
          CircleAvatar(radius: 20, backgroundColor: AppColors.primary.withValues(alpha: 0.1), child: Text(name.substring(0, 1), style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700))),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
            Text(sub, style: TextStyle(color: AppColors.muted, fontSize: 12.5), maxLines: 1, overflow: TextOverflow.ellipsis),
          ])),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(color: has ? AppColors.bad.withValues(alpha: 0.1) : const Color(0xFFEFF2F5), borderRadius: BorderRadius.circular(20)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.picture_as_pdf_outlined, size: 16, color: has ? AppColors.bad : AppColors.muted),
              const SizedBox(width: 4),
              Text(has ? 'PDF' : 'لم يسلّم', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: has ? AppColors.bad : AppColors.muted)),
            ]),
          ),
        ]),
        if (open) ...[
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: FilledButton.icon(onPressed: () {}, icon: const Icon(Icons.visibility_outlined, size: 18), label: const Text('عرض الملف'), style: FilledButton.styleFrom(backgroundColor: AppColors.primary, padding: const EdgeInsets.symmetric(vertical: 12), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))))),
            const SizedBox(width: 10),
            SizedBox(width: 96, child: TextField(decoration: InputDecoration(hintText: 'العلامة', suffixText: '/6', isDense: true, filled: true, fillColor: const Color(0xFFF6F9FB), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none)))),
          ]),
          const SizedBox(height: 6),
          Align(alignment: AlignmentDirectional.centerStart, child: Text('بحث_المنهج_التجريبي.pdf · 3.2 ميغا · 07/12/2026', style: TextStyle(color: AppColors.muted, fontSize: 11.5))),
        ],
      ]),
    );

Future<void> shot(WidgetTester t, String n) async {
  await t.runAsync(() async {
    final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 2);
    final d = await img.toByteData(format: ui.ImageByteFormat.png);
    File('/tmp/shots/$n.png').writeAsBytesSync(d!.buffer.asUint8List());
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
    final ic = FontLoader('MaterialIcons')..addFont(File('test/fonts/MaterialIcons-Regular.otf').readAsBytes().then((b) => ByteData.view(b.buffer)));
    await ic.load();
  });
  testWidgets('alt preview', (t) async {
    t.view.physicalSize = const Size(1080, 2200);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    await t.pumpWidget(host(Column(children: [
      card(head('المنهج التجريبي في التعليم'), 1, drop()),
      card(head('المنهج التجريبي في التعليم', pill: 'سُلّم'), 2, done()),
    ])));
    await t.pump();
    await shot(t, '40_alt_student');
    await t.pumpWidget(host(Column(children: [
      const Padding(padding: EdgeInsets.only(bottom: 10), child: Align(alignment: AlignmentDirectional.centerStart, child: Text('فوج 1 · 3 من 4 سلّموا', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)))),
      teacherRow('بن عيسى أمين', 'المنهج التجريبي في التعليم', has: true, open: true),
      teacherRow('حداد سارة', 'دراسة حالة مؤسسة ناشئة', has: true),
      teacherRow('مرابط يوسف', 'قياس رضا الطلبة', has: false),
    ])));
    await t.pump();
    await shot(t, '41_alt_teacher');
  });
}
