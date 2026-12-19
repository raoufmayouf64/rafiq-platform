import 'dart:io' show Platform;

import 'package:audioplayers/audioplayers.dart';
import 'package:material_ui/material_ui.dart';

import '../design_system.dart';
import '../update_check.dart';

/// The voice-over on the About screen.
///
/// It plays once when the screen opens, and it is stopped the moment the
/// screen is left: the player is disposed with the screen, so nothing keeps
/// playing in the background. The device's own volume and silent setting apply,
/// because the line goes through the media stream like any other sound.
class AboutVoice {
  /// Replaceable in tests. Returns a stop function, or null when audio is not
  /// available (a test run, or a device that refuses the player).
  static Future<void Function()?> Function() start = _start;

  static Future<void Function()?> _start() async {
    if (Platform.environment.containsKey('FLUTTER_TEST')) return null;
    try {
      final p = AudioPlayer();
      await p.setReleaseMode(ReleaseMode.stop);
      await p.play(AssetSource('about_voice.ogg'));
      return () async {
        try {
          await p.stop();
        } catch (_) {}
        try {
          await p.dispose();
        } catch (_) {}
      };
    } catch (_) {
      return null;
    }
  }
}

/// What the app is, which build he is running, and where it comes from.
class AboutScreen extends StatefulWidget {
  const AboutScreen({super.key});

  @override
  State<AboutScreen> createState() => _AboutScreenState();
}

class _AboutScreenState extends State<AboutScreen> with SingleTickerProviderStateMixin {
  // One short entrance, no loop: the header settles first, then each block.
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 650),
  )..forward();

  Future<void Function()?>? _voice;
  bool _voiceOn = false;

  @override
  void initState() {
    super.initState();
    _voice = AboutVoice.start();
    _voice!.then((stop) {
      if (!mounted) {
        // Left before the player came up: stop it at once.
        stop?.call();
        return;
      }
      setState(() => _voiceOn = stop != null);
      _stop = stop;
    });
  }

  void Function()? _stop;

  Future<void> _stopVoice() async {
    final s = _stop;
    _stop = null;
    if (mounted) setState(() => _voiceOn = false);
    s?.call();
  }

  @override
  void dispose() {
    // Leaving the screen silences it, always.
    _stop?.call();
    _c.dispose();
    super.dispose();
  }

  Widget _in(double from, double to, Widget child) {
    final curve = CurvedAnimation(
      parent: _c,
      curve: Interval(from, to, curve: Curves.easeOutCubic),
    );
    return FadeTransition(
      opacity: curve,
      child: SlideTransition(
        position: Tween<Offset>(begin: const Offset(0, 0.06), end: Offset.zero).animate(curve),
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DsPage(
      title: 'حول التطبيق',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _in(0.0, 0.55, DsCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              DsIconTile(Icons.menu_book_outlined, tint: Ds.teal, size: 48),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('الرفيق', style: Ds.h2),
                  const SizedBox(height: 2),
                  Text('الإصدار $kVersionName · بناء $kBuildNumber',
                      style: TextStyle(fontFamily: Ds.fontFamily, fontSize: 12.5, color: Ds.muted)),
                ]),
              ),
            ]),
            if (_voiceOn) ...[
              const SizedBox(height: 10),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  onPressed: _stopVoice,
                  icon: const Icon(Icons.volume_off_outlined, size: 18),
                  label: const Text('إيقاف الصوت'),
                  style: TextButton.styleFrom(
                    foregroundColor: Ds.muted,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: const Size(0, 34),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
            // The wording he had in settings, moved here word for word.
            Text(
              'الرفيق منصة تساعد الأستاذ على تسيير مقياسه في مكان واحد: قائمة الطلبة والأفواج، الحضور، '
              'النقاط، البحوث وتقييمها بالمعايير، والإعلانات. ويدخل الطالب برمز المقياس ورقم تسجيله '
              'ليرى حضوره ونقاطه وبحثه فقط.',
              style: TextStyle(fontFamily: Ds.fontFamily, fontSize: 13, height: 1.65, color: Ds.body),
            ),
          ]),
        )),
        const SizedBox(height: 12),
        _in(0.35, 1.0, DsCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const DsHead(icon: Icons.account_balance_outlined, title: 'الجهة'),
            const SizedBox(height: 10),
            Text(
              'جامعة محمد بوضياف – المسيلة',
              style: TextStyle(fontFamily: Ds.fontFamily, fontSize: 13.5, height: 1.6, color: Ds.body),
            ),
          ]),
        )),
      ]),
    );
  }
}
