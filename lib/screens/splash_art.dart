import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../brand.dart';
import '../design_system.dart';

double _seg(double p, double a, double b) => ((p - a) / (b - a)).clamp(0.0, 1.0);

/// Splash art: deep gradient, glowing logo card, ring sweep, name types in.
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
                        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.16), blurRadius: 34, offset: const Offset(0, 14))],
                      ),
                      padding: const EdgeInsets.all(26),
                      child: Image.asset('assets/logo.png', fit: BoxFit.contain),
                    ),
                  ),
                ),
              ]),
            ),
            const SizedBox(height: Ds.s6),
            SizedBox(
              height: 46,
              child: Text(
                shown,
                style: TextStyle(
                  fontFamily: Ds.fontFamily,
                  fontSize: 32,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                  height: 1.2,
                ),
              ),
            ),
            const SizedBox(height: Ds.s2),
            Opacity(
              opacity: _seg(p, 0.8, 1.0),
              child: Text('متابعة الحضور والنقاط والبحوث',
                  style: TextStyle(fontFamily: Ds.fontFamily, fontSize: 14.5, height: 1.5, color: const Color(0xD9FFFFFF))),
            ),
            const SizedBox(height: Ds.s6),
            // The loading state: a hairline track that fills with the same
            // timeline the ring uses, so the wait reads as progress.
            Opacity(
              opacity: _seg(p, 0.15, 0.35),
              child: SizedBox(
                width: 96,
                child: ClipRRect(
                  borderRadius: const BorderRadius.all(Ds.rPill),
                  child: Stack(children: [
                    Container(height: 3, color: Colors.white.withValues(alpha: 0.22)),
                    FractionallySizedBox(
                      widthFactor: p.clamp(0.0, 1.0),
                      child: Container(height: 3, color: Colors.white),
                    ),
                  ]),
                ),
              ),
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
