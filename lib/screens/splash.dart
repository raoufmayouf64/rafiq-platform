import 'dart:async';
import 'dart:io' show Platform;

import 'package:audioplayers/audioplayers.dart';
import 'package:material_ui/material_ui.dart';

import 'splash_art.dart';

/// Animated splash (about 2.2 s): the logo grows into a glowing white circle,
/// a ring sweeps around it, then the name types in.
/// Plays the short welcome line once. Never throws: if audio is unavailable the
/// app starts as usual.
class WelcomeSound {
  static Future<void> Function() play = _play;
  static bool _played = false;

  static Future<void> _play() async {
    if (_played || Platform.environment.containsKey('FLUTTER_TEST')) return;
    _played = true;
    try {
      final p = AudioPlayer();
      await p.setReleaseMode(ReleaseMode.release);
      await p.play(AssetSource('welcome.mp3'));
      p.onPlayerComplete.first.then((_) => p.dispose()).catchError((_) {});
    } catch (_) {}
  }
}

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2200))..forward();

  @override
  void initState() {
    super.initState();
    try {
      WelcomeSound.play().catchError((_) {});
    } catch (_) {}
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(animation: c, builder: (_, _) => SplashA(p: c.value));
}

class SplashGate extends StatefulWidget {
  final Widget child;
  final Duration duration;
  const SplashGate({super.key, required this.child, this.duration = const Duration(milliseconds: 2400)});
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
