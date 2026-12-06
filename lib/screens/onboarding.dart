import 'package:material_ui/material_ui.dart';

import '../brand.dart';
import '../theme.dart';

class _Slide {
  final IconData icon;
  final String title;
  final String body;
  final List<String> points;
  const _Slide(this.icon, this.title, this.body, this.points);
}

const _slides = [
  _Slide(Icons.fact_check_outlined, 'الحضور بلمسة واحدة',
      'الأستاذ يسجّل الغيابات في ثوانٍ، والطالب يتابع غياباته أولاً بأول.',
      ['تسجيل جماعي للحضور', 'نسبة الغياب لكل طالب', 'تنبيه عند تجاوز الحد']),
  _Slide(Icons.bar_chart_rounded, 'النقاط والمعدل',
      'علامات البحث والامتحانات والمشاركة تُحسب تلقائياً وتصل للطالب مباشرة.',
      ['حساب تلقائي للمعدل', 'تصدير كشف النقاط Excel', 'الطالب يرى نقاطه فقط']),
  _Slide(Icons.menu_book_outlined, 'إدارة البحوث',
      'قائمة عناوين واحدة تُوزَّع تلقائياً على كل الأفواج مع إمكانية التعديل.',
      ['12 عنواناً لكل أفواجك', 'إشعار للطالب بعنوان بحثه', 'متابعة التسليم والعلامة /6']),
  _Slide(Icons.campaign_outlined, 'إعلانات وتواصل',
      'أخبار المقياس تصل لطلبة الفوج مباشرة، وكل طالب يرى مقاييس أساتذته في مكان واحد.',
      ['إعلانات من الأستاذ', 'تسجيل مرة واحدة للطالب', 'بطاقة لكل مقياس']),
];

/// First-run intro shown before sign-in. [onDone] is called on "ابدأ" or skip.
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
    if (page == _slides.length - 1) {
      widget.onDone();
    } else {
      ctrl.nextPage(duration: const Duration(milliseconds: 350), curve: Curves.easeOutCubic);
    }
  }

  @override
  Widget build(BuildContext context) {
    final last = page == _slides.length - 1;
    return Scaffold(
      backgroundColor: Colors.white,
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.white, Colors.white, Color(0xFFE6F4F6)],
            stops: [0, 0.6, 1],
          ),
        ),
        child: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Row(children: [
                Image.asset('assets/logo.png', height: 36, errorBuilder: (_, _, _) => const SizedBox(height: 36)),
                const Spacer(),
                AnimatedOpacity(
                  opacity: last ? 0 : 1,
                  duration: const Duration(milliseconds: 200),
                  child: TextButton(
                    key: const ValueKey('onb-skip'),
                    onPressed: last ? null : widget.onDone,
                    child: const Text('تخطي', style: TextStyle(color: AppColors.muted)),
                  ),
                ),
              ]),
            ),
            Expanded(
              child: PageView.builder(
                controller: ctrl,
                itemCount: _slides.length,
                onPageChanged: (i) => setState(() => page = i),
                itemBuilder: (_, i) => _SlideView(_slides[i]),
              ),
            ),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var i = 0; i < _slides.length; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: i == page ? 24 : 8,
                  height: 8,
                  decoration: BoxDecoration(
                    gradient: i == page ? Brand.gradient : null,
                    color: i == page ? null : const Color(0xFFCBD5E1),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
            ]),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
              child: SizedBox(
                width: double.infinity,
                height: 52,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: Brand.gradient,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [BoxShadow(color: AppColors.primary.withValues(alpha: 0.25), blurRadius: 16, offset: const Offset(0, 6))],
                  ),
                  child: TextButton(
                    key: const ValueKey('onb-next'),
                    onPressed: _next,
                    child: Text(last ? 'ابدأ الآن' : 'التالي',
                        style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700)),
                  ),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _SlideView extends StatelessWidget {
  final _Slide s;
  const _SlideView(this.s);
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Container(
          width: 170,
          height: 170,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(colors: [Brand.tealLight.withValues(alpha: 0.22), Brand.teal.withValues(alpha: 0.05), Colors.transparent]),
          ),
          child: Center(
            child: Container(
              width: 104,
              height: 104,
              decoration: BoxDecoration(
                gradient: Brand.gradient,
                borderRadius: BorderRadius.circular(30),
                boxShadow: [BoxShadow(color: AppColors.primary.withValues(alpha: 0.28), blurRadius: 24, offset: const Offset(0, 10))],
              ),
              child: Icon(s.icon, color: Colors.white, size: 52),
            ),
          ),
        ),
        const SizedBox(height: 28),
        Text(s.title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: AppColors.text)),
        const SizedBox(height: 10),
        Text(s.body, textAlign: TextAlign.center, style: const TextStyle(fontSize: 14.5, height: 1.6, color: AppColors.muted)),
        const SizedBox(height: 22),
        for (final p in s.points)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Icon(Icons.check_circle, size: 18, color: Brand.tealLight),
              const SizedBox(width: 8),
              Text(p, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
            ]),
          ),
      ]),
    );
  }
}
