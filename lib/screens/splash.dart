import 'dart:async';

import 'package:flutter_animate/flutter_animate.dart';
import 'package:material_ui/material_ui.dart';

import '../brand.dart';

/// Animated splash. Latin text is forced LTR so the app's RTL root does not
/// mirror or reorder it.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Container(
        width: double.infinity,
        height: double.infinity,
        color: Colors.white,
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Soft ripples behind the mark.
            for (var i = 0; i < 3; i++)
              Container(
                width: 150.0 + i * 70,
                height: 150.0 + i * 70,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: Brand.teal.withValues(alpha: 0.20 - i * 0.05), width: 1.5),
                ),
              )
                  .animate(delay: (250 + i * 160).ms)
                  .scale(begin: const Offset(0.4, 0.4), end: const Offset(1, 1), duration: 900.ms, curve: Curves.easeOutCubic)
                  .fadeIn(duration: 500.ms),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.asset('assets/logo.png', height: 300)
                    .animate()
                    .scale(begin: const Offset(0.8, 0.8), end: const Offset(1, 1), duration: 700.ms, curve: Curves.easeOutCubic)
                    .fadeIn(duration: 400.ms),
                const SizedBox(height: 26),
                Container(
                  width: 44,
                  height: 3,
                  decoration: BoxDecoration(color: Brand.teal.withValues(alpha: 0.5), borderRadius: BorderRadius.circular(2)),
                ).animate(delay: 1200.ms).scaleX(begin: 0, end: 1, duration: 450.ms, curve: Curves.easeOut).fadeIn(),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Shows the splash for [duration], then fades to [child].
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
