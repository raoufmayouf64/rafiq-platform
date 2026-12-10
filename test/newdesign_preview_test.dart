import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class P {
  final String id, name;
  final Color bg, card, ink, muted, primary, accent, line, onPrimary;
  final Color? g2;
  final double r;
  final bool shadow, dark, bigHeader;
  const P(this.id, this.name, {required this.bg, required this.card, required this.ink, required this.muted, required this.primary, required this.accent, required this.line, this.onPrimary = Colors.white, this.g2, this.r = 16, this.shadow = false, this.dark = false, this.bigHeader = false});
}

const ps = [
  P('H1', 'زمردي دافئ', bg: Color(0xFFF5F2EA), card: Colors.white, ink: Color(0xFF1B2B27), muted: Color(0xFF7B8782), primary: Color(0xFF0F6B5C), accent: Color(0xFFC9A24B), line: Color(0xFFE6E0D2), r: 18, shadow: true),
  P('H2', 'ليلي أنيق', bg: Color(0xFF0E1621), card: Color(0xFF172433), ink: Color(0xFFEAF1F8), muted: Color(0xFF8CA0B3), primary: Color(0xFF4CC9F0), accent: Color(0xFF8B8CFF), line: Color(0xFF243447), onPrimary: Color(0xFF06222E), r: 18, dark: true),
  P('H3', 'أكاديمي كلاسيكي', bg: Color(0xFFFBF8F3), card: Colors.white, ink: Color(0xFF2A1A1F), muted: Color(0xFF86777B), primary: Color(0xFF7A1F3D), accent: Color(0xFFB08D57), line: Color(0xFFE5DACB), r: 6),
  P('H4', 'عصري ملوّن', bg: Color(0xFFF4F2FF), card: Colors.white, ink: Color(0xFF1F1B3A), muted: Color(0xFF7D79A0), primary: Color(0xFF5B3FD9), g2: Color(0xFF9B6BFF), accent: Color(0xFFFF7A59), line: Color(0xFFE4E0FA), r: 24, shadow: true, bigHeader: true),
  P('H6', 'سماوي هادئ', bg: Color(0xFFF7FAFC), card: Colors.white, ink: Color(0xFF16313F), muted: Color(0xFF8AA0AE), primary: Color(0xFF2F8FD0), accent: Color(0xFF7CC4E8), line: Color(0xFFEAF0F4), r: 20),
  P('H7', 'طيني دافئ', bg: Color(0xFFFFF8F2), card: Colors.white, ink: Color(0xFF3B2418), muted: Color(0xFF9A8174), primary: Color(0xFFC4572D), accent: Color(0xFFE9A23B), line: Color(0xFFF1E3D6), r: 20, shadow: true),
  P('H8', 'رمادي فحمي ونعناعي', bg: Color(0xFF15181C), card: Color(0xFF1F2429), ink: Color(0xFFF1F4F2), muted: Color(0xFF94A0A0), primary: Color(0xFF3DDC97), accent: Color(0xFFF2C14E), line: Color(0xFF2B3238), onPrimary: Color(0xFF07281A), r: 14, dark: true),
  P('H5', 'أبيض وأسود بلمسة برتقالية', bg: Colors.white, card: Colors.white, ink: Color(0xFF111111), muted: Color(0xFF777777), primary: Color(0xFF111111), accent: Color(0xFFFF6B00), line: Color(0xFFE3E3E3), r: 10),
];

BoxDecoration card(P p, {Color? color, double? r}) => BoxDecoration(
    color: color ?? p.card,
    borderRadius: BorderRadius.circular(r ?? p.r),
    border: p.shadow ? null : Border.all(color: p.line),
    boxShadow: p.shadow ? [BoxShadow(color: p.primary.withValues(alpha: 0.10), blurRadius: 18, offset: const Offset(0, 6))] : null);

TextStyle ts(P p, double s, {FontWeight w = FontWeight.w500, Color? c}) => TextStyle(fontFamily: 'Tajawal', fontSize: s, fontWeight: w, color: c ?? p.ink);

Widget phone(P p, Widget body, int tab) => Container(
    width: 390, height: 780,
    decoration: BoxDecoration(color: p.bg, borderRadius: BorderRadius.circular(34), border: Border.all(color: p.dark ? const Color(0xFF3A4A5C) : const Color(0xFF222222), width: 7)),
    clipBehavior: Clip.antiAlias,
    child: Column(children: [
      Expanded(child: body),
      Container(
        height: 66,
        decoration: BoxDecoration(color: p.card, border: Border(top: BorderSide(color: p.line))),
        child: Row(children: [
          for (final e in [[Icons.dashboard_outlined, 'الرئيسية'], [Icons.groups_outlined, 'الطلبة'], [Icons.fact_check_outlined, 'الحضور'], [Icons.grade_outlined, 'النقاط']].asMap().entries)
            Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(e.value[0] as IconData, color: e.key == tab ? p.accent == p.primary ? p.primary : (p.id == 'H5' ? p.accent : p.primary) : p.muted),
              Text(e.value[1] as String, style: ts(p, 11, w: e.key == tab ? FontWeight.w700 : FontWeight.w500, c: e.key == tab ? (p.id == 'H5' ? p.accent : p.primary) : p.muted)),
            ])),
        ]),
      ),
    ]));

Widget header(P p, String title, String sub, {bool pill = true}) {
  final fg = (p.bigHeader || p.id == 'H3') ? Colors.white : p.ink;
  final box = Container(
    width: double.infinity,
    padding: EdgeInsets.fromLTRB(18, 34, 18, p.bigHeader ? 56 : 16),
    decoration: p.bigHeader
        ? BoxDecoration(gradient: LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [p.primary, p.g2!]), borderRadius: const BorderRadius.vertical(bottom: Radius.circular(34)))
        : p.id == 'H3'
            ? BoxDecoration(color: p.primary, border: Border(bottom: BorderSide(color: p.accent, width: 3)))
            : BoxDecoration(color: p.dark ? p.bg : p.card, border: Border(bottom: BorderSide(color: p.line))),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Icon(Icons.menu, color: fg),
        const Spacer(),
        Icon(Icons.notifications_none, color: fg),
      ]),
      const SizedBox(height: 14),
      Text(sub, style: ts(p, 13, c: fg.withValues(alpha: 0.75))),
      Text(title, style: ts(p, 22, w: FontWeight.w700, c: fg)),
      if (pill) ...[
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
              color: p.bigHeader || p.id == 'H3' ? Colors.white.withValues(alpha: 0.18) : (p.id == 'H5' ? p.ink : p.primary.withValues(alpha: 0.12)),
              borderRadius: BorderRadius.circular(30)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.unfold_more, size: 18, color: p.bigHeader || p.id == 'H3' || p.id == 'H5' ? Colors.white : p.primary),
            const SizedBox(width: 6),
            Text('المنهجية العلمية · ماستر 1', style: ts(p, 13, w: FontWeight.w700, c: p.bigHeader || p.id == 'H3' || p.id == 'H5' ? Colors.white : p.primary)),
          ]),
        ),
      ],
    ]),
  );
  return box;
}

Widget stat(P p, IconData i, String n, String l, int k) {
  final tint = [p.primary, p.accent, p.primary, p.accent][k % 4];
  return Expanded(
      child: Container(
    padding: const EdgeInsets.all(12),
    decoration: card(p),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(width: 34, height: 34, decoration: BoxDecoration(color: tint.withValues(alpha: p.dark ? 0.2 : 0.12), borderRadius: BorderRadius.circular(p.r * 0.6)), child: Icon(i, size: 19, color: tint)),
      const SizedBox(height: 10),
      Text(n, style: ts(p, 24, w: FontWeight.w700)),
      Text(l, style: ts(p, 12, c: p.muted)),
    ]),
  ));
}

Widget homeScreen(P p) => Column(children: [
      header(p, 'صباح الخير، أستاذ', 'مرحبا'),
      Expanded(
        child: Transform.translate(
          offset: Offset(0, p.bigHeader ? -34 : 0),
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 8), children: [
            Row(children: [stat(p, Icons.groups_outlined, '42', 'طالب', 0), const SizedBox(width: 10), stat(p, Icons.how_to_reg_outlined, '37', 'حاضرون اليوم', 1)]),
            const SizedBox(height: 10),
            Row(children: [stat(p, Icons.assignment_outlined, '18', 'بحث مرسل', 2), const SizedBox(width: 10), stat(p, Icons.mark_email_unread_outlined, '5', 'طلبات جديدة', 3)]),
            const SizedBox(height: 16),
            Text('اختصارات', style: ts(p, 14, w: FontWeight.w700)),
            const SizedBox(height: 8),
            Row(children: [
              for (final e in [[Icons.add_task, 'تسجيل حصة'], [Icons.person_add_alt, 'إضافة طالب'], [Icons.upload_file, 'استيراد'], [Icons.share_outlined, 'البوابة']])
                Expanded(child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: card(p),
                  child: Column(children: [Icon(e[0] as IconData, color: p.id == 'H5' ? p.accent : p.primary), const SizedBox(height: 6), Text(e[1] as String, style: ts(p, 11, w: FontWeight.w600))]),
                )),
            ]),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: card(p),
              child: Row(children: [
                Container(width: 4, height: 44, decoration: BoxDecoration(color: p.accent, borderRadius: BorderRadius.circular(4))),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('الحصة القادمة', style: ts(p, 12, c: p.muted)),
                  Text('الفوج 2 · الاثنين 10:00', style: ts(p, 15, w: FontWeight.w700)),
                ])),
                Icon(Icons.chevron_left, color: p.muted),
              ]),
            ),
          ]),
        ),
      ),
    ]);

Widget studentsScreen(P p) => Column(children: [
      header(p, 'الطلبة', 'المنهجية العلمية', pill: false),
      Expanded(
        child: Transform.translate(
          offset: Offset(0, p.bigHeader ? -34 : 0),
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 14, 16, 8), children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: card(p),
              child: Row(children: [Icon(Icons.search, color: p.muted), const SizedBox(width: 8), Text('ابحث بالاسم أو رقم التسجيل', style: ts(p, 13, c: p.muted))]),
            ),
            const SizedBox(height: 12),
            Row(children: [
              for (final c in ['الكل', 'فوج 1', 'فوج 2', 'فوج 3'].asMap().entries)
                Container(
                  margin: const EdgeInsetsDirectional.only(end: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                  decoration: BoxDecoration(color: c.key == 0 ? (p.id == 'H5' ? p.accent : p.primary) : p.card, borderRadius: BorderRadius.circular(30), border: c.key == 0 ? null : Border.all(color: p.line)),
                  child: Text(c.value, style: ts(p, 12.5, w: FontWeight.w700, c: c.key == 0 ? p.onPrimary : p.muted)),
                ),
            ]),
            const SizedBox(height: 12),
            for (final s in [['بن عيسى أمينة', '202131045', 'فوج 1', 96], ['حمداني يوسف', '202131118', 'فوج 1', 88], ['مرابط سارة', '202132007', 'فوج 2', 100], ['قاسمي عبد الرحمان', '202132093', 'فوج 2', 71], ['زيتوني ليلى', '202133012', 'فوج 3', 92]].asMap().entries)
              Container(
                margin: const EdgeInsets.only(bottom: 9),
                padding: const EdgeInsets.all(12),
                decoration: card(p),
                child: Row(children: [
                  Container(
                    width: 42, height: 42, alignment: Alignment.center,
                    decoration: BoxDecoration(shape: p.id == 'H3' || p.id == 'H5' ? BoxShape.rectangle : BoxShape.circle, borderRadius: p.id == 'H3' || p.id == 'H5' ? BorderRadius.circular(p.r) : null, color: [p.primary, p.accent][s.key % 2].withValues(alpha: p.dark ? 0.22 : 0.14)),
                    child: Text((s.value[0] as String).substring(0, 1), style: ts(p, 17, w: FontWeight.w700, c: [p.primary, p.accent][s.key % 2] == p.ink ? p.ink : [p.primary, p.accent][s.key % 2])),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(s.value[0] as String, style: ts(p, 14.5, w: FontWeight.w700)),
                    Text('${s.value[1]} · ${s.value[2]}', style: ts(p, 12, c: p.muted)),
                  ])),
                  Text('${s.value[3]}%', style: ts(p, 14, w: FontWeight.w700, c: (s.value[3] as int) < 75 ? const Color(0xFFE5484D) : (p.id == 'H5' ? p.ink : p.primary))),
                ]),
              ),
          ]),
        ),
      ),
    ]);

Widget splash(P p) => Container(
    width: 390, height: 780,
    decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(34),
        border: Border.all(color: p.dark ? const Color(0xFF3A4A5C) : const Color(0xFF222222), width: 7),
        gradient: (p.bigHeader || p.id == 'H3' || p.id == 'H1') ? LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [p.primary, p.g2 ?? p.primary.withValues(alpha: 0.82)]) : null,
        color: p.bg),
    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      Container(
        width: 108, height: 108, alignment: Alignment.center,
        decoration: BoxDecoration(color: (p.bigHeader || p.id == 'H3' || p.id == 'H1') ? Colors.white : p.card, borderRadius: BorderRadius.circular(p.id == 'H3' ? 22 : 34), border: p.id == 'H5' ? Border.all(color: p.accent, width: 3) : null),
        child: Icon(Icons.menu_book_rounded, size: 56, color: p.id == 'H5' ? p.accent : p.primary),
      ),
      const SizedBox(height: 22),
      Text('الرفيق', style: ts(p, 38, w: FontWeight.w700, c: (p.bigHeader || p.id == 'H3' || p.id == 'H1') ? Colors.white : p.ink)),
      const SizedBox(height: 6),
      Text('منصة الأستاذ والطالب', style: ts(p, 15, c: (p.bigHeader || p.id == 'H3' || p.id == 'H1') ? Colors.white70 : p.muted)),
      const SizedBox(height: 40),
      Container(
        margin: const EdgeInsets.symmetric(horizontal: 40),
        padding: const EdgeInsets.symmetric(vertical: 14),
        alignment: Alignment.center,
        decoration: BoxDecoration(color: (p.bigHeader || p.id == 'H3' || p.id == 'H1') ? Colors.white : (p.id == 'H5' ? p.accent : p.primary), borderRadius: BorderRadius.circular(p.r)),
        child: Text('تسجيل الدخول', style: ts(p, 15, w: FontWeight.w700, c: (p.bigHeader || p.id == 'H3' || p.id == 'H1') ? p.primary : p.onPrimary)),
      ),
    ]));

final key = GlobalKey();

void main() {
  setUpAll(() async {
    final l = FontLoader('Tajawal');
    for (final f in ['Regular', 'Medium', 'Bold']) {
      l.addFont(rootBundle.load('assets/fonts/Tajawal-$f.ttf'));
    }
    await l.load();
    final ic = FontLoader('MaterialIcons')..addFont(File('test/fonts/MaterialIcons-Regular.otf').readAsBytes().then((b) => ByteData.view(b.buffer)));
    await ic.load();
  });
  for (final p in ps) {
    testWidgets('design ${p.id}', (t) async {
      t.view.physicalSize = const Size(1300, 840);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(RepaintBoundary(
          key: key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            locale: const Locale('ar'),
            builder: (_, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
            home: Scaffold(
                backgroundColor: const Color(0xFFE9EEF2),
                body: Center(child: Row(mainAxisSize: MainAxisSize.min, children: [
                  splash(p),
                  const SizedBox(width: 24),
                  phone(p, homeScreen(p), 0),
                  const SizedBox(width: 24),
                  phone(p, studentsScreen(p), 1),
                ]))),
          )));
      await t.pump(const Duration(milliseconds: 300));
      await t.runAsync(() async {
        final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final img = await b.toImage(pixelRatio: 1.2);
        final d = await img.toByteData(format: ui.ImageByteFormat.png);
        Directory('/tmp/nd').createSync(recursive: true);
        File('/tmp/nd/${p.id}.png').writeAsBytesSync(d!.buffer.asUint8List());
      });
    });
  }
}
