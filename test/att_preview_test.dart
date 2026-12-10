import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const pr = Color(0xFF0A7BA6), ink = Color(0xFF0F172A), mu = Color(0xFF64748B), ln = Color(0xFFE2E8F0);
const good = Color(0xFF15803D), bad = Color(0xFFB91C1C);
TextStyle t(double s, {FontWeight w = FontWeight.w500, Color c = ink}) => TextStyle(fontFamily: 'Tajawal', fontSize: s, fontWeight: w, color: c);
final names = ['بن عيسى أمين', 'حداد سارة', 'مزيان يوسف', 'بلقاسم ليلى', 'عمراني كريم', 'قادري إيمان', 'سعداوي نور الدين', 'خليفي مروة'];
final st = [0, 1, 0, 2, 0, 0, 1, 0]; // 0 present 1 absent 2 excused
Color fg(int s) => [good, bad, pr][s];
String nm(int s) => ['حاضر', 'غياب', 'مبرر'][s];

Widget pill(int s) => Container(
    width: 96, height: 36, alignment: Alignment.center,
    decoration: BoxDecoration(color: fg(s).withValues(alpha: .12), borderRadius: BorderRadius.circular(10)),
    child: Row(mainAxisSize: MainAxisSize.min, children: [Text(nm(s), style: t(13.5, w: FontWeight.w700, c: fg(s))), Icon(Icons.expand_more, size: 18, color: fg(s))]));

Widget bar(String title) => Container(height: 56, color: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 16), child: Row(children: [Text(title, style: t(19, w: FontWeight.w700)), const Spacer(), const Icon(Icons.add), const SizedBox(width: 14), const Icon(Icons.download_outlined)]));

// B: one day at a time, arrows + calendar header, big "mark all present".
Widget optB() => Column(children: [
      bar('سجل الحضور'),
      Container(
        color: Colors.white, padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
        child: Column(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
            decoration: BoxDecoration(color: pr.withValues(alpha: .08), borderRadius: BorderRadius.circular(16)),
            child: Row(children: [
              const Icon(Icons.chevron_right, color: pr, size: 30),
              Expanded(child: Column(children: [
                Text('الثلاثاء 8 ديسمبر 2026', style: t(16, w: FontWeight.w800)),
                Text('الحصة 6 من 12 · فوج 01', style: t(12.5, c: mu)),
              ])),
              const Icon(Icons.chevron_left, color: mu, size: 30),
            ]),
          ),
          const SizedBox(height: 10),
          Row(children: [
            for (final e in [['حاضر', 5, good], ['غياب', 2, bad], ['مبرر', 1, pr]])
              Expanded(child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 4), padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(border: Border.all(color: ln), borderRadius: BorderRadius.circular(12)),
                child: Column(children: [Text('${e[1]}', style: t(20, w: FontWeight.w800, c: e[2] as Color)), Text(e[0] as String, style: t(12, c: mu))]),
              )),
          ]),
          const SizedBox(height: 10),
          Container(height: 42, alignment: Alignment.center, decoration: BoxDecoration(border: Border.all(color: good), borderRadius: BorderRadius.circular(12)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.done_all, color: good, size: 20), const SizedBox(width: 6), Text('تحديد الكل حاضر', style: t(14, w: FontWeight.w700, c: good))])),
        ]),
      ),
      Expanded(child: ListView(children: [
        for (var i = 0; i < names.length; i++)
          Container(
            height: 62, padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: ln))),
            child: Row(children: [
              CircleAvatar(radius: 17, backgroundColor: pr.withValues(alpha: .1), child: Text('${i + 1}', style: t(13, w: FontWeight.w700, c: pr))),
              const SizedBox(width: 12),
              Expanded(child: Text(names[i], style: t(14.5, w: FontWeight.w600))),
              pill(st[i]),
            ]),
          ),
      ])),
    ]);

// C: overview table, dates as column headers (weekday + day), tap a cell -> same sheet.
Widget optC() {
  final days = [['الثلاثاء', '3', 'نوف'], ['الثلاثاء', '10', 'نوف'], ['الثلاثاء', '17', 'نوف'], ['الثلاثاء', '24', 'نوف'], ['الثلاثاء', '1', 'ديس'], ['الثلاثاء', '8', 'ديس']];
  Widget cell(int s) => Container(width: 44, height: 44, alignment: Alignment.center, child: Container(width: 30, height: 30, alignment: Alignment.center,
      decoration: BoxDecoration(color: fg(s).withValues(alpha: .14), borderRadius: BorderRadius.circular(9)),
      child: Icon([Icons.check, Icons.close, Icons.description_outlined][s], size: 17, color: fg(s))));
  return Column(children: [
    bar('سجل الحضور'),
    Container(color: Colors.white, padding: const EdgeInsets.fromLTRB(16, 4, 16, 10), child: Row(children: [
      for (final e in [['حاضر', Icons.check, good], ['غياب', Icons.close, bad], ['مبرر', Icons.description_outlined, pr]]) ...[
        Icon(e[1] as IconData, size: 16, color: e[2] as Color), const SizedBox(width: 3), Text(e[0] as String, style: t(12, c: mu)), const SizedBox(width: 14)],
      const Spacer(), Text('اضغط على أي خانة للتغيير', style: t(11.5, c: mu)),
    ])),
    Container(color: const Color(0xFFF1F5F9), height: 66, child: Row(children: [
      SizedBox(width: 120, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 14), child: Text('الطالب', style: t(12, c: mu)))),
      for (var i = 0; i < days.length; i++)
        Container(width: 44, margin: const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(color: i == days.length - 1 ? pr : null, borderRadius: BorderRadius.circular(10)),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text(days[i][0].substring(0, 3), style: t(10, c: i == days.length - 1 ? Colors.white70 : mu)),
            Text(days[i][1], style: t(16, w: FontWeight.w800, c: i == days.length - 1 ? Colors.white : ink)),
            Text(days[i][2], style: t(10, c: i == days.length - 1 ? Colors.white70 : mu)),
          ])),
      Expanded(child: Center(child: Text('/2', style: t(12, c: mu)))),
    ])),
    Expanded(child: ListView(children: [
      for (var i = 0; i < names.length; i++)
        Container(height: 48, decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: ln))), child: Row(children: [
          SizedBox(width: 120, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 14), child: Text(names[i], maxLines: 1, overflow: TextOverflow.ellipsis, style: t(13, w: FontWeight.w600)))),
          for (var j = 0; j < days.length; j++) cell(j == days.length - 1 ? st[i] : (i * 3 + j) % 7 == 0 ? 1 : 0),
          Expanded(child: Center(child: Text(i == 1 ? '1.67' : '2.00', style: t(13, w: FontWeight.w700)))),
        ])),
    ])),
    Container(height: 12, color: Colors.white),
  ]);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final key = GlobalKey();
  setUpAll(() async {
    final l = FontLoader('Tajawal');
    for (final f in ['Regular', 'Medium', 'Bold']) {
      l.addFont(rootBundle.load('assets/fonts/Tajawal-$f.ttf'));
    }
    await l.load();
    final ic = FontLoader('MaterialIcons')..addFont(File('test/fonts/MaterialIcons-Regular.otf').readAsBytes().then((b) => ByteData.view(b.buffer)));
    await ic.load();
  });
  for (final e in {'B': optB, 'C': optC}.entries) {
    testWidgets('att ${e.key}', (tt) async {
      tt.view.physicalSize = const Size(430, 820);
      tt.view.devicePixelRatio = 1;
      addTearDown(tt.view.reset);
      await tt.pumpWidget(RepaintBoundary(
          key: key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            locale: const Locale('ar'),
            builder: (_, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
            home: Scaffold(backgroundColor: const Color(0xFFF8FAFC), body: SafeArea(child: e.value())),
          )));
      await tt.pump(const Duration(milliseconds: 300));
      await tt.runAsync(() async {
        final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final img = await b.toImage(pixelRatio: 2);
        final d = await img.toByteData(format: ui.ImageByteFormat.png);
        File('/downloads/att_${e.key}.png').writeAsBytesSync(d!.buffer.asUint8List());
      });
    });
  }
}
