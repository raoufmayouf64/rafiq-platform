import 'package:material_ui/material_ui.dart';

/// Brand colours. Teal #0D9488 is the identity colour.
class Brand {
  static const teal = Color(0xFF0A7BA6);
  static const tealDark = Color(0xFF06639E);
  static const tealLight = Color(0xFF1AB5A0);
  static const mint = Color(0xFFD9F2F1);
  static const gradient = LinearGradient(
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
    colors: [Color(0xFF1AB5A0), teal, tealDark],
    stops: [0, 0.5, 1],
  );
}

/// The mark: a reader (circle) above an open book. Drawn in a 100x100 box.
class LogoMarkPainter extends CustomPainter {
  final Color color;
  final Color accent;
  const LogoMarkPainter({this.color = Colors.white, this.accent = Brand.mint});

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 100;
    canvas.scale(s);

    Path page(bool left) {
      // Left page, mirrored for the right one around x = 50.
      final p = Path()
        ..moveTo(47, 78)
        ..cubicTo(40, 68, 27, 64, 14, 67)
        ..lineTo(14, 43)
        ..cubicTo(27, 40, 40, 44, 47, 54)
        ..close();
      if (left) return p;
      return p.transform((Matrix4.identity()
            ..translateByDouble(100, 0, 0, 1)
            ..scaleByDouble(-1, 1, 1, 1))
          .storage);
    }

    final book = Paint()..color = color;
    canvas.drawPath(page(true), book);
    canvas.drawPath(page(false), book);

    // Lower page edge, gives the book depth.
    final edge = Paint()
      ..color = accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;
    final base = Path()
      ..moveTo(18, 74)
      ..cubicTo(30, 71, 41, 74, 50, 82)
      ..cubicTo(59, 74, 70, 71, 82, 74);
    canvas.drawPath(base, edge);

    // The reader: head and a rising arc (shoulders) above the spine.
    canvas.drawCircle(const Offset(50, 25), 9, book);
    final arc = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5.5
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(const Rect.fromLTWH(34, 34, 32, 26), 3.5, 2.45, false, arc);
  }

  @override
  bool shouldRepaint(covariant LogoMarkPainter old) => old.color != color || old.accent != accent;
}

/// Rounded-square tile with the mark. [bleed] draws a full square (for icons).
class LogoTile extends StatelessWidget {
  final double size;
  final bool bleed;
  const LogoTile({super.key, this.size = 120, this.bleed = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: Brand.gradient,
        borderRadius: BorderRadius.circular(bleed ? 0 : size * 0.26),
        boxShadow: bleed
            ? null
            : [
                BoxShadow(
                  color: Brand.tealDark.withValues(alpha: 0.35),
                  blurRadius: size * 0.2,
                  offset: Offset(0, size * 0.08),
                ),
              ],
      ),
      child: Padding(
        padding: EdgeInsets.all(size * 0.14),
        child: CustomPaint(painter: const LogoMarkPainter()),
      ),
    );
  }
}

/// The mark alone, teal on a transparent/white background.
class LogoMark extends StatelessWidget {
  final double size;
  const LogoMark({super.key, this.size = 120});
  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: const CustomPaint(painter: LogoMarkPainter(color: Brand.teal, accent: Brand.tealLight)),
      );
}
