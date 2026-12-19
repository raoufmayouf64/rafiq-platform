import 'package:material_ui/material_ui.dart';

import '../design_system.dart';
import '../update_check.dart';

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

  @override
  void dispose() {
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
