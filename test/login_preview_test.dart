import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const pr = Color(0xFF0A7BA6), dk = Color(0xFF06639E), te = Color(0xFF1AB5A0), ink = Color(0xFF0F172A), mu = Color(0xFF64748B), ln = Color(0xFFE2E8F0);
TextStyle t(double s, {FontWeight w = FontWeight.w500, Color c = ink}) => TextStyle(fontFamily: 'Tajawal', fontSize: s, fontWeight: w, color: c);
const grad = LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [dk, te]);

Widget field(String label, IconData i, {bool pass = false, Color fill = Colors.white, bool border = true}) => Container(
      height: 54,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(14), border: border ? Border.all(color: ln) : null),
      child: Row(children: [
        Icon(i, color: mu, size: 21),
        const SizedBox(width: 10),
        Expanded(child: Text(label, style: t(14.5, c: mu))),
        if (pass) const Icon(Icons.visibility_outlined, color: mu, size: 21),
      ]),
    );

Widget links() => Column(children: [
      Text('نسيت كلمة السر؟', style: t(13.5, w: FontWeight.w700, c: pr)),
      const SizedBox(height: 14),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        Text('ليس لديك حساب؟ ', style: t(13.5, c: mu)),
        Text('إنشاء حساب جديد', style: t(13.5, w: FontWeight.w700, c: pr)),
      ]),
    ]);

Widget btn(String s, {bool g = true}) => Container(
      height: 54, alignment: Alignment.center,
      decoration: BoxDecoration(gradient: g ? grad : null, color: g ? null : pr, borderRadius: BorderRadius.circular(14), boxShadow: [BoxShadow(color: pr.withValues(alpha: 0.28), blurRadius: 16, offset: const Offset(0, 6))]),
      child: Text(s, style: t(16, w: FontWeight.w700, c: Colors.white)),
    );

Widget seg() => Container(
      height: 48, padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: const Color(0xFFEEF3F7), borderRadius: BorderRadius.circular(14)),
      child: Row(children: [
        Expanded(child: Container(alignment: Alignment.center, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(11), boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.07), blurRadius: 6, offset: const Offset(0, 2))]), child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [const Icon(Icons.school_outlined, size: 18, color: pr), const SizedBox(width: 6), Text('أستاذ', style: t(14, w: FontWeight.w700, c: pr))]))),
        Expanded(child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [const Icon(Icons.person_outline, size: 18, color: mu), const SizedBox(width: 6), Text('طالب', style: t(14, w: FontWeight.w600, c: mu))])),
      ]),
    );

Widget shell(Widget c) => Container(
    width: 390, height: 780,
    decoration: BoxDecoration(color: const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(34), border: Border.all(color: const Color(0xFF222222), width: 7)),
    clipBehavior: Clip.antiAlias,
    child: c);

Widget logo(double h) => Image.asset('assets/logo.png', height: h);

// A: clean white, soft glow, segmented control, gradient button
Widget optA() => shell(Stack(children: [
      Positioned(top: -90, left: -70, child: Container(width: 260, height: 260, decoration: BoxDecoration(shape: BoxShape.circle, color: te.withValues(alpha: 0.10)))),
      Positioned(top: 40, right: -90, child: Container(width: 220, height: 220, decoration: BoxDecoration(shape: BoxShape.circle, color: pr.withValues(alpha: 0.08)))),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 26),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const SizedBox(height: 70),
          Center(child: logo(120)),
          const SizedBox(height: 8),
          Center(child: Text('نظام المتابعة البيداغوجية وإدارة الحضور والتقييمات', textAlign: TextAlign.center, style: t(12.5, c: mu))),
          const SizedBox(height: 30),
          seg(),
          const SizedBox(height: 22),
          Text('مرحبا بعودتك', style: t(22, w: FontWeight.w700)),
          const SizedBox(height: 4),
          Text('سجّل دخولك لمتابعة مقاييسك', style: t(13.5, c: mu)),
          const SizedBox(height: 18),
          field('البريد الجامعي', Icons.mail_outline),
          const SizedBox(height: 12),
          field('كلمة السر', Icons.lock_outline, pass: true),
          const SizedBox(height: 20),
          btn('دخول'),
          const SizedBox(height: 18),
          links(),
        ]),
      ),
    ]));

// B: gradient hero with curve, floating form card
Widget optB() => shell(Stack(children: [
      Container(height: 330, decoration: const BoxDecoration(gradient: grad, borderRadius: BorderRadius.vertical(bottom: Radius.circular(44)))),
      Positioned(top: 60, left: 0, right: 0, child: Column(children: [
        Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(26), boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.12), blurRadius: 18, offset: const Offset(0, 8))]), child: logo(86)),
        const SizedBox(height: 14),
        Text('منصة الرفيق', style: t(24, w: FontWeight.w700, c: Colors.white)),
        Text('المتابعة البيداغوجية بين الأستاذ والطالب', style: t(12.5, c: Colors.white70)),
      ])),
      Positioned(top: 262, left: 20, right: 20, child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(26), boxShadow: [BoxShadow(color: dk.withValues(alpha: 0.14), blurRadius: 28, offset: const Offset(0, 10))]),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          seg(),
          const SizedBox(height: 18),
          field('البريد الجامعي', Icons.mail_outline, fill: const Color(0xFFF6F9FB), border: false),
          const SizedBox(height: 12),
          field('كلمة السر', Icons.lock_outline, pass: true, fill: const Color(0xFFF6F9FB), border: false),
          const SizedBox(height: 18),
          btn('تسجيل الدخول'),
          const SizedBox(height: 16),
          links(),
        ]),
      )),
    ]));

// C: minimal, underline tabs, big whitespace, solid button
Widget optC() => shell(Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SizedBox(height: 64),
        Align(alignment: AlignmentDirectional.centerStart, child: logo(78)),
        const SizedBox(height: 26),
        Text('تسجيل الدخول', style: t(28, w: FontWeight.w700)),
        const SizedBox(height: 6),
        Text('أهلا بك في الرفيق، منصتك للمتابعة البيداغوجية', style: t(13.5, c: mu)),
        const SizedBox(height: 26),
        Row(children: [
          for (final e in [['أستاذ', true], ['طالب', false]])
            Expanded(child: Column(children: [
              Text(e[0] as String, style: t(15, w: FontWeight.w700, c: e[1] as bool ? pr : mu)),
              const SizedBox(height: 8),
              Container(height: 3, decoration: BoxDecoration(color: e[1] as bool ? pr : ln, borderRadius: BorderRadius.circular(3))),
            ])),
        ]),
        const SizedBox(height: 26),
        Text('البريد الجامعي', style: t(12.5, w: FontWeight.w700, c: mu)),
        const SizedBox(height: 6),
        field('name@univ.dz', Icons.alternate_email, fill: const Color(0xFFF3F6F9), border: false),
        const SizedBox(height: 16),
        Text('كلمة السر', style: t(12.5, w: FontWeight.w700, c: mu)),
        const SizedBox(height: 6),
        field('••••••••', Icons.lock_outline, pass: true, fill: const Color(0xFFF3F6F9), border: false),
        const SizedBox(height: 26),
        btn('دخول', g: false),
        const SizedBox(height: 22),
        links(),
      ]),
    ));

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
  final opts = {'L1': optA, 'L2': optB, 'L3': optC};
  for (final e in opts.entries) {
    testWidgets('login ${e.key}', (tt) async {
      tt.view.physicalSize = const Size(430, 820);
      tt.view.devicePixelRatio = 1;
      addTearDown(tt.view.reset);
      await tt.pumpWidget(RepaintBoundary(
          key: key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            locale: const Locale('ar'),
            builder: (_, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
            home: Scaffold(backgroundColor: const Color(0xFFE9EEF2), body: Center(child: e.value())),
          )));
      await tt.runAsync(() async {
        final ctx = tt.element(find.byType(Scaffold));
        await precacheImage(const AssetImage('assets/logo.png'), ctx);
      });
      await tt.pump(const Duration(milliseconds: 300));
      await tt.runAsync(() async {
        final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final img = await b.toImage(pixelRatio: 2);
        final d = await img.toByteData(format: ui.ImageByteFormat.png);
        Directory('/tmp/nd').createSync(recursive: true);
        File('/tmp/nd/${e.key}.png').writeAsBytesSync(d!.buffer.asUint8List());
      });
    });
  }
}
