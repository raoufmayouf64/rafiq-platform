import 'dart:async';

import 'package:flutter_animate/flutter_animate.dart';
import 'package:material_ui/material_ui.dart';

import '../brand.dart';

/// Animated splash: soft gradient wash, logo reveal with a light sweep,
/// and a gradient progress bar. Latin text is forced LTR.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.white, Colors.white, Color(0xFFE6F4F6)],
            stops: [0, 0.6, 1],
          ),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Halo behind the logo.
            Container(
              width: 340,
              height: 340,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(colors: [
                  Brand.tealLight.withValues(alpha: 0.16),
                  Brand.teal.withValues(alpha: 0.05),
                  Colors.transparent,
                ]),
              ),
            ).animate().scale(begin: const Offset(0.5, 0.5), end: const Offset(1, 1), duration: 1100.ms, curve: Curves.easeOutCubic).fadeIn(duration: 700.ms),
            Image.asset('assets/logo.png', height: 320)
                .animate()
                .fadeIn(duration: 600.ms, curve: Curves.easeOut)
                .scale(begin: const Offset(0.88, 0.88), end: const Offset(1, 1), duration: 900.ms, curve: Curves.easeOutCubic)
                .slideY(begin: 0.04, end: 0, duration: 900.ms, curve: Curves.easeOutCubic)
                .shimmer(delay: 900.ms, duration: 900.ms, color: Colors.white.withValues(alpha: 0.85)),
            Align(
              alignment: const Alignment(0, 0.82),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 150,
                    height: 4,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(2),
                      child: Stack(children: [
                        Container(color: Brand.teal.withValues(alpha: 0.12)),
                        Container(decoration: const BoxDecoration(gradient: LinearGradient(colors: [Brand.tealDark, Brand.tealLight])))
                            .animate(delay: 500.ms)
                            .scaleX(begin: 0, end: 1, alignment: Alignment.centerLeft, duration: 1600.ms, curve: Curves.easeInOutCubic),
                      ]),
                    ),
                  ).animate(delay: 400.ms).fadeIn(duration: 400.ms),
                  const SizedBox(height: 14),
                  const Text('جارٍ التحميل', style: TextStyle(fontFamily: 'Tajawal', fontSize: 13, color: Color(0xFF5B7C8A)))
                      .animate(delay: 600.ms)
                      .fadeIn(duration: 500.ms),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class SplashGate extends StatefulWidget {
  final Widget child;
  final Duration duration;
  const SplashGate({super.key, required this.child, this.duration = const Duration(milliseconds: 2300)});
  @override
  State<SplashGate> createState() => _SplashGateState();
}

class _SplashGateState extends State<SplashGate> {
  bool done = false;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer(widget.duration, () {
      if (mounted) setState(() => done = true);
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 400),
      child: done ? widget.child : const SplashScreen(key: ValueKey('splash')),
    );
  }
}
