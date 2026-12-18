import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../design_system.dart';

const _dark = Color(0xFF06639E), _mid = Color(0xFF0A7BA6), _teal = Color(0xFF1AB5A0);

Widget _card({required Widget child, double r = 24, EdgeInsets? pad}) => Container(
      padding: pad ?? const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(r),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.09), blurRadius: 42, offset: const Offset(0, 20))],
      ),
      child: child,
    );

Widget _row(String n, bool ok) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(children: [
        CircleAvatar(
            radius: 16,
            backgroundColor: Ds.pale,
            child: Text(n.substring(0, 1),
                style: TextStyle(fontFamily: Ds.fontFamily, color: Ds.teal, fontWeight: FontWeight.w800))),
        const SizedBox(width: 10),
        Expanded(
            child: Text(n,
                style: TextStyle(fontFamily: Ds.fontFamily, fontWeight: FontWeight.w700, fontSize: 15, color: Ds.ink))),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(
              color: ok ? const Color(0xFFDCFCE7) : const Color(0xFFFEE2E2),
              borderRadius: const BorderRadius.all(Ds.rPill)),
          child: Text(ok ? 'حاضر' : 'غائب',
              style: TextStyle(
                  fontFamily: Ds.fontFamily,
                  color: ok ? const Color(0xFF15803D) : const Color(0xFFB91C1C),
                  fontWeight: FontWeight.w800,
                  fontSize: 12.5)),
        ),
      ]),
    );

Widget _art(int i) {
  switch (i) {
    case 0:
      return Transform.rotate(angle: -0.04, child: _card(child: Column(mainAxisSize: MainAxisSize.min, children: [
        Row(children: [const Icon(Icons.groups_rounded, color: _mid), const SizedBox(width: 8), const Text('الفوج 03', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17)), const Spacer(), Text('الحصة 5', style: TextStyle(color: Colors.grey.shade600))]),
        const Divider(height: 20),
        _row('أحمد بن علي', true), _row('سارة مرابط', true), _row('يوسف قادة', false), _row('ليلى حدّاد', true),
      ])));
    case 1:
      return Column(mainAxisSize: MainAxisSize.min, children: [
        _card(child: Column(children: [
          const Text('المعدل', style: TextStyle(color: Colors.grey, fontWeight: FontWeight.w700)),
          const Text('15.5', style: TextStyle(fontSize: 64, fontWeight: FontWeight.w900, color: _mid, height: 1.1)),
          const SizedBox(height: 8),
          SizedBox(height: 90, child: Row(crossAxisAlignment: CrossAxisAlignment.end, mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            for (final h in [0.5, 0.75, 0.6, 1.0, 0.85])
              Container(width: 30, height: 90 * h, decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), gradient: const LinearGradient(begin: Alignment.bottomCenter, end: Alignment.topCenter, colors: [_dark, _teal]))),
          ])),
        ])),
        const SizedBox(height: 12),
        Wrap(alignment: WrapAlignment.center, children: [
          for (final t in ['بحث /6', 'امتحان /5', 'مشاركة /2']) Container(margin: const EdgeInsets.symmetric(horizontal: 4), padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7), decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(20)), child: Text(t, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13))),
        ]),
      ]);
    case 2:
      return Stack(alignment: Alignment.center, children: [
        Transform.translate(offset: const Offset(0, 46), child: Transform.rotate(angle: 0.09, child: Opacity(opacity: 0.55, child: _card(child: const SizedBox(width: 250, height: 70))))),
        Transform.translate(offset: const Offset(0, 22), child: Transform.rotate(angle: -0.06, child: Opacity(opacity: 0.8, child: _card(child: const SizedBox(width: 262, height: 70))))),
        _card(child: SizedBox(width: 280, child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [const Icon(Icons.menu_book_rounded, color: _mid), const SizedBox(width: 8), Text('بحثك', style: TextStyle(color: Colors.grey.shade600, fontWeight: FontWeight.w700))]),
          const SizedBox(height: 8),
          const Text('أثر وسائل التواصل على التحصيل الدراسي', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, height: 1.4)),
          const SizedBox(height: 12),
          Row(children: [
            Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), decoration: BoxDecoration(color: const Color(0xFFE6F4F6), borderRadius: BorderRadius.circular(20)), child: const Text('قيد الإنجاز', style: TextStyle(color: _mid, fontWeight: FontWeight.w700, fontSize: 12))),
            const Spacer(),
            const Text('5 / 6', style: TextStyle(color: _mid, fontWeight: FontWeight.w900, fontSize: 18)),
          ]),
        ]))),
      ]);
    default:
      return _card(child: SizedBox(width: 290, child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [const CircleAvatar(radius: 16, backgroundColor: _teal, child: Icon(Icons.campaign_rounded, color: Colors.white, size: 18)), const SizedBox(width: 10), const Text('إعلان من الأستاذ', style: TextStyle(fontWeight: FontWeight.w800)), const Spacer(), Icon(Icons.circle, size: 10, color: Colors.red.shade400)]),
        const SizedBox(height: 12),
        const Text('تأجيل حصة الأحد إلى الاثنين على الساعة 10:00.', style: TextStyle(fontSize: 15.5, height: 1.5)),
        const SizedBox(height: 14),
        Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: const Color(0xFFE6F4F6), borderRadius: BorderRadius.circular(12)), child: const Row(children: [Icon(Icons.notifications_active_outlined, size: 16, color: _mid), SizedBox(width: 6), Flexible(child: Text('أرسل لك الأستاذ عنوان بحثك', style: TextStyle(color: _mid, fontWeight: FontWeight.w700, fontSize: 12.5)))])),
      ])));
  }
}

const _slides = [
  ['الحضور بلمسة', 'سجّل غيابات الفوج في ثوانٍ.', [Color(0xFF053B66), _mid]],
  ['نقاطك محسوبة', 'المعدل يظهر تلقائياً للأستاذ والطالب.', [_dark, _teal]],
  ['بحوثك منظمة', 'عنوان لكل طالب، وتسليم وعلامة.', [Color(0xFF0A5C8A), Color(0xFF16A394)]],
  ['كل جديد يصلك', 'إعلانات وإشعارات داخل التطبيق.', [Color(0xFF0B6E9E), _teal]],
];

Widget _page(int i, bool last, VoidCallback next, VoidCallback skip) {
  final s = _slides[i];
  return Scaffold(
    body: Container(
      width: double.infinity,
      height: double.infinity,
      decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: (s[2] as List<Color>))),
      child: Stack(children: [
        Positioned(top: -80, left: -60, child: Container(width: 280, height: 280, decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: 0.08)))),
        Positioned(bottom: 120, right: -90, child: Container(width: 260, height: 260, decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: 0.07)))),
        SafeArea(
          child: Column(children: [
            Padding(padding: const EdgeInsets.fromLTRB(20, 8, 20, 0), child: Row(children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.16), borderRadius: const BorderRadius.all(Ds.rPill)),
                child: Text('${i + 1}/4',
                    style: TextStyle(
                        fontFamily: Ds.fontFamily,
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 12)),
              ),
              const Spacer(),
              if (!last)
                TextButton(
                  key: const ValueKey('onb-skip'),
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Ds.rPill)),
                  ),
                  onPressed: skip,
                  child: Text('تخطي',
                      style: TextStyle(
                          fontFamily: Ds.fontFamily, color: Colors.white, fontWeight: FontWeight.w800, fontSize: 14)),
                ),
            ])),
            Expanded(flex: 6, child: Center(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 26), child: FittedBox(fit: BoxFit.scaleDown, child: SizedBox(width: 330, child: Center(child: _art(i))))))),
            Expanded(flex: 4, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 28), child: Column(mainAxisAlignment: MainAxisAlignment.start, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s[0] as String,
                  style: TextStyle(
                      fontFamily: Ds.fontFamily,
                      color: Colors.white,
                      fontSize: 34,
                      fontWeight: FontWeight.w800,
                      height: 1.2)),
              const SizedBox(height: 10),
              Text(s[1] as String,
                  style: TextStyle(
                      fontFamily: Ds.fontFamily, color: const Color(0xE6FFFFFF), fontSize: 16.5, height: 1.55)),
              const Spacer(),
              Row(children: [
                for (var d = 0; d < 4; d++)
                  AnimatedContainer(
                    duration: Ds.base,
                    curve: Ds.ease,
                    margin: const EdgeInsetsDirectional.only(end: 6),
                    width: d == i ? 24 : 7,
                    height: 7,
                    decoration: BoxDecoration(
                        color: d == i ? Colors.white : Colors.white.withValues(alpha: 0.38),
                        borderRadius: const BorderRadius.all(Ds.rPill)),
                  ),
                const Spacer(),
                GestureDetector(
                  key: const ValueKey('onb-next'),
                  onTap: next,
                  child: Container(
                    width: 62,
                    height: 62,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.18), blurRadius: 22, offset: const Offset(0, 10))],
                    ),
                    child: Icon(last ? Icons.check_rounded : Icons.arrow_forward_rounded, color: Ds.teal, size: 28),
                  ),
                ),
              ]),
              const SizedBox(height: 24),
            ]))),
          ]),
        ),
      ]),
    ),
  );
}


/// First-run intro: four swipeable screens, shown once before sign-in.
class OnboardingScreen extends StatefulWidget {
  final VoidCallback onDone;
  const OnboardingScreen({super.key, required this.onDone});
  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final ctrl = PageController();
  int page = 0;

  @override
  void dispose() {
    ctrl.dispose();
    super.dispose();
  }

  void _next() {
    if (page >= 3) {
      widget.onDone();
    } else {
      ctrl.nextPage(duration: const Duration(milliseconds: 350), curve: Curves.easeOutCubic);
    }
  }

  @override
  Widget build(BuildContext context) => PageView.builder(
        controller: ctrl,
        itemCount: 4,
        onPageChanged: (i) => setState(() => page = i),
        itemBuilder: (_, i) => _page(i, i == 3, _next, widget.onDone),
      );
}

/// Shows the intro once on first launch, before sign-in. Signed-in users and
/// people who finished or skipped it go straight to [child].
class OnboardingGate extends StatefulWidget {
  final Widget child;
  final bool Function() signedIn;
  const OnboardingGate({super.key, required this.child, required this.signedIn});
  @override
  State<OnboardingGate> createState() => _OnboardingGateState();
}

class _OnboardingGateState extends State<OnboardingGate> {
  static const _k = 'onboarded_v1';
  bool? show;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    var seen = false;
    try {
      seen = (await SharedPreferences.getInstance()).getBool(_k) ?? false;
    } catch (_) {}
    if (mounted) setState(() => show = !seen && !widget.signedIn());
  }

  Future<void> _done() async {
    setState(() => show = false);
    try {
      await (await SharedPreferences.getInstance()).setBool(_k, true);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    if (show == null) return const Scaffold(backgroundColor: Colors.white);
    return show! ? OnboardingScreen(onDone: _done) : widget.child;
  }
}
