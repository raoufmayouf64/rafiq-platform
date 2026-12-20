import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuth;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../data/sb.dart';
import '../data/supabase_reports.dart';

import '../app_state.dart';
import '../design_system.dart';
import '../reports.dart';
import '../update_check.dart';

/// The institution the app belongs to: two lines, nothing else.
const String kUniversityLine = 'جامعة محمد بوضياف – المسيلة';
const String kMinistryLine = 'مشروع وزاري في إطار وزارة التعليم العالي والبحث العلمي';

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

/// What the app is, which build he is running, how to use it, and how to reach
/// him about a problem.
///
/// One card holds the whole page: the mark, the name, the build as a chip, the
/// words he wrote about the app, the three steps a teacher needs, and the way
/// to report a problem. The university is a single quiet line under the card,
/// not a second card competing with it.
///
/// The entrance is built as movement, not as a fade: the card travels up and
/// settles with a small overshoot while the mark turns into place and a ring
/// sweeps round it, the name and the chip land after it, then the blocks rise
/// one after another. One controller, about a second, then everything holds.
class AboutScreen extends StatefulWidget {
  /// Replaceable in tests. In the app the reports go to Firestore.
  final ReportsSource? reports;

  /// 'teacher' or 'student': the same screen, with the steps that belong to
  /// whoever is reading it, and the same role sent with a problem report.
  final String role;
  const AboutScreen({super.key, this.reports, this.role = 'teacher'});

  @override
  State<AboutScreen> createState() => _AboutScreenState();
}

class _AboutScreenState extends State<AboutScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1250),
  )..forward();

  Animation<double> _a(double from, double to, Curve curve) =>
      CurvedAnimation(parent: _c, curve: Interval(from, to, curve: curve));

  Future<void Function()?>? _voice;
  bool _voiceOn = false;
  void Function()? _stop;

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

  @override
  Widget build(BuildContext context) {
    final rise = _a(0.0, 0.42, Curves.easeOutCubic);
    final pop = _a(0.0, 0.48, Curves.easeOutBack);
    final mark = _a(0.06, 0.44, Curves.easeOutBack);
    final ring = _a(0.08, 0.56, Curves.easeInOut);
    final name = _a(0.20, 0.52, Curves.easeOutCubic);
    final chip = _a(0.30, 0.58, Curves.easeOutBack);
    final about = _a(0.40, 0.72, Curves.easeOutCubic);
    final steps = _a(0.50, 0.82, Curves.easeOutCubic);
    final help = _a(0.62, 0.92, Curves.easeOutCubic);
    final foot = _a(0.72, 1.0, Curves.easeOutCubic);

    return DsPage(
      title: 'حول التطبيق',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        AnimatedBuilder(
          animation: _c,
          builder: (context, _) => Transform.translate(
            offset: Offset(0, 56 * (1 - rise.value)),
            child: Transform.scale(
              scale: 0.91 + 0.09 * pop.value,
              child: DsCard(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 18),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Center(
                    child: SizedBox(
                      width: 140,
                      height: 140,
                      child: Transform.rotate(
                        angle: (1 - mark.value) * 0.22,
                        child: Transform.scale(
                          scale: 0.70 + 0.30 * mark.value,
                          child: Stack(alignment: Alignment.center, children: [
                            CustomPaint(size: const Size(140, 140), painter: _RingPainter(ring.value)),
                            Container(
                              width: 104,
                              height: 104,
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: Colors.white,
                                boxShadow: [
                                  BoxShadow(
                                    color: Ds.teal.withValues(alpha: 0.20),
                                    blurRadius: 22,
                                    offset: const Offset(0, 8),
                                  ),
                                  BoxShadow(
                                    color: Ds.teal.withValues(alpha: 0.10),
                                    blurRadius: 2,
                                    spreadRadius: 1,
                                  ),
                                ],
                              ),
                              // The app's own mark, cut from the launcher icon:
                              // the real logo, sharp at any size.
                              child: Image.asset('assets/logo_mark.png', fit: BoxFit.contain),
                            ),
                          ]),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Transform.translate(
                    offset: Offset(0, 14 * (1 - name.value)),
                    child: Text(
                      'الرفيق',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: Ds.fontFamily,
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        color: Ds.ink,
                        height: 1.25,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Center(
                    child: Transform.scale(
                      scale: 0.76 + 0.24 * chip.value,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                        decoration: BoxDecoration(
                          color: Ds.pale,
                          borderRadius: const BorderRadius.all(Ds.rPill),
                          border: Border.all(color: Ds.line),
                        ),
                        child: Text(
                          'الإصدار $kVersionName · بناء $kBuildNumber',
                          style: TextStyle(
                            fontFamily: Ds.fontFamily,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: Ds.teal,
                            height: 1.3,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _riseIn(about, 14, _devCard()),
                  const SizedBox(height: 20),
                  Container(height: 1, color: Ds.line),
                  const SizedBox(height: 18),
                  _riseIn(about, 14, _head('من هو الرفيق')),
                  const SizedBox(height: 12),
                  _riseIn(
                    about,
                    14,
                    Text(
                      'الرفيق منصة تساعد الأستاذ على تسيير مقياسه في مكان واحد: قائمة الطلبة والأفواج، '
                      'الحضور، النقاط، البحوث وتقييمها بالمعايير، والإعلانات.',
                      style: TextStyle(fontFamily: Ds.fontFamily, fontSize: 13.5, height: 1.85, color: Ds.body),
                    ),
                  ),
                  const SizedBox(height: 10),
                  _riseIn(
                    about,
                    14,
                    Text(
                      'والطالب يبعث طلب انضمام للمقياس، وبعد موافقة الأستاذ يشوف حضوره ونقاطه وبحثه فقط.',
                      style: TextStyle(fontFamily: Ds.fontFamily, fontSize: 13.5, height: 1.85, color: Ds.body),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Container(height: 1, color: Ds.line),
                  const SizedBox(height: 18),
                  _riseIn(steps, 14, _head('كيفاش تستعمل التطبيق')),
                  const SizedBox(height: 14),
                  for (final step in _steps())
                    Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: _riseIn(steps, 14, _step(step.$1, step.$2, step.$3)),
                    ),
                  const SizedBox(height: 20),
                  _riseIn(help, 14, _HelpRow(onTap: () => _report(context))),
                ]),
              ),
            ),
          ),
        ),
        if (_voiceOn) ...[
          const SizedBox(height: 12),
          _riseIn(
            foot,
            12,
            Align(
              alignment: AlignmentDirectional.center,
              child: _StopVoice(onTap: _stopVoice),
            ),
          ),
        ],
        const SizedBox(height: 16),
        _riseIn(foot, 20, _institution()),
      ]),
    );
  }

  /// Who the app belongs to, under the card and quiet: the university, and one
  /// plain line about the ministry.
  Widget _institution() => Column(children: [
        Text(
          kUniversityLine,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: Ds.fontFamily,
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: Ds.body,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          kMinistryLine,
          textAlign: TextAlign.center,
          style: TextStyle(fontFamily: Ds.fontFamily, fontSize: 11.5, color: Ds.muted, height: 1.6),
        ),
      ]);

  /// The three steps, in the words of whoever is reading: the teacher runs the
  /// module, the student follows it.
  List<(String, String, String)> _steps() => widget.role == 'student'
      ? const [
          ('1', 'اطلب الانضمام للمقياس', 'المقياس اللي ينشره أستاذك لتخصصك وفوجك يبان في التطبيق، اضغط عليه واطلب الانضمام، والأستاذ يوافق عليه.'),
          ('2', 'تابع حضورك', 'تشوف في كل حصة إذا كنت حاضر أو غايب، وتشوف مجموع حضورك.'),
          ('3', 'شوف نقاطك وارفع بحثك', 'تشوف علامتك في المعايير الخمسة والمجموع، وترفع ملف بحثك PDF.'),
        ]
      : const [
          ('1', 'انشر المقياس ووافق على الطلبات', 'من الإعدادات اضغط «نشر / تحديث المقياس»، وطلبات طلبتك تلقاها في «طلبات الطلبة» توافق عليها.'),
          ('2', 'سجّل الحصة والحضور', 'من «الحضور» اختر الفوج والحصة، ثم علّم الحاضر والغائب.'),
          ('3', 'أدخل النقاط وتابع البحوث', 'من «علامة المراقبة المستمرة» أدخل علامات المعايير الخمسة، ومن «إدارة البحوث» تابع بحث كل طالب.'),
        ];

  /// A section head inside the card: a teal rule and a bold line.
  /// Who built the app: one quiet card, the name standing out.
  Widget _devCard() => Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
          color: Ds.pale,
          borderRadius: const BorderRadius.all(Ds.rCard),
          border: Border.all(color: Ds.line),
        ),
        child: Row(children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: Ds.card,
              shape: BoxShape.circle,
              border: Border.all(color: Ds.teal.withValues(alpha: 0.35)),
            ),
            child: Icon(Icons.code_rounded, size: 19, color: Ds.teal),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('مطور تطبيق',
                  style: TextStyle(
                      fontFamily: Ds.fontFamily, fontSize: 11.5, fontWeight: FontWeight.w700, color: Ds.muted)),
              const SizedBox(height: 3),
              Text('رؤوف معيوف',
                  style: TextStyle(
                      fontFamily: Ds.fontFamily, fontSize: 15, fontWeight: FontWeight.w800, color: Ds.ink, height: 1.3)),
            ]),
          ),
        ]),
      );

  Widget _head(String title) => Row(children: [
        Container(
          width: 4,
          height: 16,
          decoration: BoxDecoration(color: Ds.teal, borderRadius: BorderRadius.circular(2)),
        ),
        const SizedBox(width: 10),
        Expanded(child: Text(title, style: Ds.h3)),
      ]);

  /// One numbered step: the number in a pale disc, the action in bold, and one
  /// plain line under it.
  Widget _step(String n, String title, String body) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 26,
            height: 26,
            alignment: Alignment.center,
            decoration: BoxDecoration(shape: BoxShape.circle, color: Ds.pale),
            child: Text(
              n,
              style: TextStyle(
                fontFamily: Ds.fontFamily,
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: Ds.teal,
                height: 1,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                title,
                style: TextStyle(
                  fontFamily: Ds.fontFamily,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: Ds.ink,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                body,
                style: TextStyle(fontFamily: Ds.fontFamily, fontSize: 12.5, height: 1.7, color: Ds.body),
              ),
            ]),
          ),
        ],
      );

  /// Who is writing: the teacher's name as the app knows it, and the build he
  /// is on, so the message arrives with context and he never has to ask.
  ({String role, String name}) _who(BuildContext context) {
    var name = '';
    try {
      name = context.read<AppState>().course.profName.trim();
    } catch (_) {
      name = '';
    }
    if (name.isEmpty) {
      try {
        final u = FirebaseAuth.instance.currentUser;
        name = (u?.displayName ?? '').trim();
        if (name.isEmpty) name = (u?.email ?? '').split('@').first;
      } catch (_) {
        // No auth available: the message simply goes without a name.
      }
    }
    return (role: widget.role == 'student' ? 'طالب' : 'أستاذ', name: name);
  }

  /// The way out of a problem: a short form, sent into the app and kept for
  /// the platform's owner. The build and the sender travel with it, so nothing
  /// has to be asked back.
  Future<void> _report(BuildContext context) async {
    final who = _who(context);
    // Built on send, not on open: a phone without a store still shows the form
    // and reports the failure instead of crashing on the way in.
    ReportsSource? source = widget.reports;
    final ctl = TextEditingController();
    var busy = false;
    var sent = false;
    var failed = false;

    if (!context.mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Ds.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (c) => StatefulBuilder(
        builder: (c, setSheet) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(c).viewInsets.bottom),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(color: Ds.line, borderRadius: BorderRadius.circular(2)),
                  ),
                ),
                const SizedBox(height: 16),
                if (sent) ...[
                  Center(
                    child: Container(
                      width: 56,
                      height: 56,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(shape: BoxShape.circle, color: Ds.pale),
                      child: Icon(Icons.check_rounded, size: 30, color: Ds.teal),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text('وصلت رسالتك', textAlign: TextAlign.center, style: Ds.h2),
                  const SizedBox(height: 6),
                  Text(
                    'شكراً، تُقرأ رسالتك وتُجاب في أقرب وقت.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontFamily: Ds.fontFamily, fontSize: 13, height: 1.7, color: Ds.body),
                  ),
                  const SizedBox(height: 16),
                  DsPrimary(label: 'إغلاق', onPressed: () => Navigator.pop(c)),
                ] else ...[
                  Text('عندي مشكل', style: Ds.h2),
                  const SizedBox(height: 6),
                  Text(
                    'اكتب المشكل بكلامك. تُرسل معه نسخة التطبيق واسمك ودورك، فيوصل للأستاذ مباشرة.',
                    style: TextStyle(fontFamily: Ds.fontFamily, fontSize: 13, height: 1.7, color: Ds.body),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: ctl,
                    maxLines: 5,
                    maxLength: 600,
                    textDirection: TextDirection.rtl,
                    style: TextStyle(fontFamily: Ds.fontFamily, fontSize: 13.5, height: 1.7, color: Ds.ink),
                    decoration: InputDecoration(
                      hintText: 'شنو صار؟',
                      hintStyle: TextStyle(fontFamily: Ds.fontFamily, fontSize: 13, color: Ds.muted),
                      filled: true,
                      fillColor: Ds.soft,
                      counterStyle: TextStyle(fontFamily: Ds.fontFamily, fontSize: 11, color: Ds.muted),
                      border: const OutlineInputBorder(
                        borderRadius: BorderRadius.all(Ds.rField),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  if (failed) ...[
                    const SizedBox(height: 4),
                    Text(
                      'ما قدرتش نبعث الرسالة. تحقق من الاتصال وأعد المحاولة.',
                      style: TextStyle(fontFamily: Ds.fontFamily, fontSize: 12.5, height: 1.6, color: Ds.bad),
                    ),
                  ],
                  const SizedBox(height: 12),
                  DsPrimary(
                    label: 'أرسل',
                    icon: Icons.send_outlined,
                    busy: busy,
                    onPressed: busy
                        ? null
                        : () async {
                            final text = ctl.text.trim();
                            if (text.isEmpty) return;
                            setSheet(() {
                              busy = true;
                              failed = false;
                            });
                            try {
                              source ??= kUseSupabase ? SupabaseReports() : FirestoreReports();
                              await source!.send(
                                text: text,
                                name: who.name,
                                role: who.role == 'طالب' ? 'student' : 'teacher',
                              );
                              if (!c.mounted) return;
                              setSheet(() {
                                busy = false;
                                sent = true;
                              });
                            } catch (_) {
                              if (!c.mounted) return;
                              setSheet(() {
                                busy = false;
                                failed = true;
                              });
                            }
                          },
                  ),
                ],
              ]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _riseIn(Animation<double> p, double dy, Widget child) => AnimatedBuilder(
        animation: p,
        builder: (context, c) => Transform.translate(offset: Offset(0, dy * (1 - p.value)), child: c),
        child: child,
      );
}

/// The «عندي مشكل» row at the end of the card.
class _HelpRow extends StatelessWidget {
  final VoidCallback onTap;
  const _HelpRow({required this.onTap});

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: const BorderRadius.all(Ds.rField),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: Ds.soft,
              borderRadius: const BorderRadius.all(Ds.rField),
              border: Border.all(color: Ds.line),
            ),
            child: Row(children: [
              DsIconTile(Icons.support_agent_outlined, tint: Ds.teal, size: 38),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('عندي مشكل',
                      style: TextStyle(
                          fontFamily: Ds.fontFamily,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: Ds.ink)),
                  const SizedBox(height: 2),
                  Text('راسلني وأجاوبك في أقرب وقت',
                      style: TextStyle(fontFamily: Ds.fontFamily, fontSize: 12, color: Ds.muted)),
                ]),
              ),
              Icon(Icons.chevron_right, size: 20, color: Ds.muted),
            ]),
          ),
        ),
      );
}

/// The stop control for the voice-over: only there while it is playing.
class _StopVoice extends StatelessWidget {
  final VoidCallback onTap;
  const _StopVoice({required this.onTap});

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: const BorderRadius.all(Ds.rPill),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: Ds.soft,
              borderRadius: const BorderRadius.all(Ds.rPill),
              border: Border.all(color: Ds.line),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.volume_off_outlined, size: 17, color: Ds.muted),
              const SizedBox(width: 7),
              Text('إيقاف الصوت',
                  style: TextStyle(
                      fontFamily: Ds.fontFamily,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: Ds.body)),
            ]),
          ),
        ),
      );
}

class _RingPainter extends CustomPainter {
  final double t;
  _RingPainter(this.t);

  @override
  void paint(Canvas c, Size s) {
    final r = Rect.fromCircle(center: s.center(Offset.zero), radius: s.width / 2 - 3);
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = Ds.teal.withValues(alpha: 0.18 * t);
    c.drawArc(r, 0, math.pi * 2, false, base);
    // The sweep is bright while it travels, then fades back to a quiet ring.
    final sweep = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..color = Ds.teal.withValues(alpha: 0.9 * (1 - 0.80 * t));
    c.drawArc(r, -math.pi / 2, math.pi * 2 * t, false, sweep);
  }

  @override
  bool shouldRepaint(_RingPainter o) => o.t != t;
}
