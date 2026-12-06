import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../brand.dart';

double _seg(double p, double a, double b) => ((p - a) / (b - a)).clamp(0.0, 1.0);

/// Direction A: deep gradient, glowing logo card, ring sweep, name types in.
class SplashA extends StatelessWidget {
  final double p; // 0..1 timeline
  const SplashA({super.key, required this.p});
  @override
  Widget build(BuildContext context) {
    final logoIn = Curves.easeOutBack.transform(_seg(p, 0.05, 0.4));
    final ring = Curves.easeInOut.transform(_seg(p, 0.3, 0.8));
    final text = _seg(p, 0.6, 0.9);
    const name = 'منصة الرفيق';
    final shown = name.substring(0, (name.length * text).round());
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [Color(0xFF053B66), Brand.tealDark, Brand.teal, Brand.tealLight], stops: [0, 0.35, 0.7, 1]),
        ),
        child: Stack(alignment: Alignment.center, children: [
          Positioned(top: -90, left: -70, child: _blob(260, 0.10)),
          Positioned(bottom: -110, right: -80, child: _blob(320, 0.12)),
          Positioned(top: 140, right: 30, child: _blob(60, 0.10)),
          Column(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(
              width: 280,
              height: 280,
              child: Stack(alignment: Alignment.center, children: [
                Container(
                  width: 250 * logoIn,
                  height: 250 * logoIn,
                  decoration: BoxDecoration(shape: BoxShape.circle, gradient: RadialGradient(colors: [Colors.white.withValues(alpha: 0.35 * logoIn), Colors.transparent])),
                ),
                CustomPaint(size: const Size(260, 260), painter: _RingPainter(ring)),
                Opacity(
                  opacity: logoIn.clamp(0, 1),
                  child: Transform.scale(
                    scale: 0.6 + 0.4 * logoIn,
                    child: Container(
                      width: 200,
                      height: 200,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.25), blurRadius: 40, offset: const Offset(0, 16))],
                      ),
                      padding: const EdgeInsets.all(26),
                      child: Image.asset('assets/logo.png', fit: BoxFit.contain),
                    ),
                  ),
                ),
              ]),
            ),
            const SizedBox(height: 30),
            SizedBox(
              height: 44,
              child: Text(shown, style: const TextStyle(fontFamily: 'Tajawal', fontSize: 32, fontWeight: FontWeight.w800, color: Colors.white, letterSpacing: 0.5)),
            ),
            const SizedBox(height: 6),
            Opacity(
              opacity: _seg(p, 0.8, 1.0),
              child: const Text('متابعة الحضور والنقاط والبحوث', style: TextStyle(fontFamily: 'Tajawal', fontSize: 14, color: Color(0xCCFFFFFF))),
            ),
          ]),
        ]),
      ),
    );
  }

  Widget _blob(double s, double a) => Container(width: s, height: s, decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: a)));
}

class _RingPainter extends CustomPainter {
  final double t;
  _RingPainter(this.t);
  @override
  void paint(Canvas c, Size s) {
    final r = Rect.fromCircle(center: s.center(Offset.zero), radius: s.width / 2 - 4);
    final base = Paint()..style = PaintingStyle.stroke..strokeWidth = 2..color = Colors.white.withValues(alpha: 0.18 * t);
    c.drawArc(r, 0, math.pi * 2, false, base);
    final sweep = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..color = Colors.white;
    c.drawArc(r, -math.pi / 2, math.pi * 2 * t, false, sweep);
  }

  @override
  bool shouldRepaint(_RingPainter o) => o.t != t;
}

/// Direction B: light, premium. Pages fan open behind the logo, which rises out.
class SplashB extends StatelessWidget {
  final double p;
  const SplashB({super.key, required this.p});
  @override
  Widget build(BuildContext context) {
    final open = Curves.easeOutCubic.transform(_seg(p, 0.05, 0.55));
    final rise = Curves.easeOutCubic.transform(_seg(p, 0.35, 0.8));
    final text = _seg(p, 0.7, 1.0);
    return Scaffold(
      backgroundColor: Colors.white,
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.white, Color(0xFFEAF6F8), Color(0xFFD6EEF1)], stops: [0, 0.55, 1])),
        child: Stack(alignment: Alignment.center, children: [
          Positioned(top: -120, right: -100, child: _glow(320, Brand.tealLight)),
          Positioned(bottom: -140, left: -110, child: _glow(360, Brand.teal)),
          Column(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(
              width: 300,
              height: 300,
              child: Stack(alignment: Alignment.center, children: [
                for (var i = 0; i < 5; i++)
                  Transform.translate(
                    offset: Offset(0, 40),
                    child: Transform.rotate(
                      angle: (i - 2) * 0.22 * open,
                      alignment: Alignment.bottomCenter,
                      child: Opacity(
                        opacity: (0.35 + 0.13 * i) * open,
                        child: Container(
                          width: 150,
                          height: 190,
                          margin: const EdgeInsets.only(bottom: 0),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Brand.tealLight.withValues(alpha: 0.9), Brand.tealDark]),
                            boxShadow: [BoxShadow(color: Brand.tealDark.withValues(alpha: 0.2), blurRadius: 14, offset: const Offset(0, 6))],
                          ),
                        ),
                      ),
                    ),
                  ),
                Transform.translate(
                  offset: Offset(0, 30 - 60 * rise),
                  child: Opacity(
                    opacity: rise,
                    child: Container(
                      width: 190,
                      height: 190,
                      decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, boxShadow: [BoxShadow(color: Brand.tealDark.withValues(alpha: 0.25), blurRadius: 36, offset: const Offset(0, 14))]),
                      padding: const EdgeInsets.all(24),
                      child: Image.asset('assets/logo.png', fit: BoxFit.contain),
                    ),
                  ),
                ),
              ]),
            ),
            const SizedBox(height: 26),
            Opacity(
              opacity: text,
              child: Transform.translate(
                offset: Offset(0, 10 * (1 - text)),
                child: Column(children: [
                  ShaderMask(
                    shaderCallback: (r) => Brand.gradient.createShader(r),
                    child: const Text('منصة الرفيق', style: TextStyle(fontFamily: 'Tajawal', fontSize: 32, fontWeight: FontWeight.w800, color: Colors.white)),
                  ),
                  const SizedBox(height: 6),
                  const Text('رفيقك في الدراسة والتدريس', style: TextStyle(fontFamily: 'Tajawal', fontSize: 14, color: Color(0xFF5B7C8A))),
                ]),
              ),
            ),
          ]),
        ]),
      ),
    );
  }

  Widget _glow(double s, Color c) => Container(width: s, height: s, decoration: BoxDecoration(shape: BoxShape.circle, gradient: RadialGradient(colors: [c.withValues(alpha: 0.22), c.withValues(alpha: 0)])));
}
