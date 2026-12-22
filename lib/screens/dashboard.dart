import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../data/backend.dart';

import '../app_state.dart';
import '../assignments.dart';
import '../calc.dart';
import '../models.dart';
import '../scope.dart';
import '../theme.dart';
import '../widgets.dart';
import '../design_system.dart';

/// The teacher's home: the module's headline numbers, the five criteria, what
/// needs attention, and his announcements. Same numbers and same destinations
/// as before; only the surface changed.
class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final s = app.view;
    if (app.loading) return const LoadingList();
    final att = Calc.classAttendance(s);
    final avg = Calc.classAverage(s);
    final means = Calc.criteriaMeans(s);
    final alerts = Calc.alerts(s);
    return _Enter(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 96),
        children: [
          _Hero(
            name: s.course.name,
            line: [s.course.level, s.course.semester].where((e) => e.isNotEmpty).join(' · '),
            stats: [
              ('طالب مسجّل', '${s.students.length}'),
              ('الحضور', att == null ? '—' : '${(att * 100).round()}%'),
              ('نقاط المراقبة المستمرة', Calc.fmt(avg)),
            ],
          ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: _Kpi(
                label: 'الطلبة المسجلون',
                value: '${s.students.length}',
                icon: Icons.groups_2_outlined,
                tint: AppColors.primary,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _Kpi(
                label: 'نسبة الحضور',
                value: att == null ? '—' : '${(att * 100).round()}%',
                icon: Icons.fact_check_outlined,
                tint: const Color(0xFF1AB5A0),
              ),
            ),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: _GroupsCount(
                code: s.course.portalCode,
                year: s.course.level,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _Kpi(
                label: 'الحصص المنجزة',
                value: '${s.sessions.length}',
                icon: Icons.event_available_outlined,
                tint: AppColors.warn,
              ),
            ),
          ]),
          const SizedBox(height: 14),
          _Card(
            icon: Icons.bar_chart_rounded,
            title: 'المعايير الخمسة مرجّحة',
            hint: 'مساهمة كل معيار في المعدل',
            child: SizedBox(
              height: 196,
              child: s.students.isEmpty
                  ? Center(child: Text('لا توجد بيانات بعد', style: TextStyle(color: AppColors.muted)))
                  : _Chart(means: means),
            ),
          ),
          _Card(
            icon: Icons.notifications_none_rounded,
            title: 'تنبيهات',
            badge: alerts.isEmpty ? null : '${alerts.length}',
            accent: alerts.isEmpty ? null : AppColors.warn,
            child: alerts.isEmpty
                ? Text('لا توجد تنبيهات حالياً', style: TextStyle(color: AppColors.muted))
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final a in alerts.take(8))
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Container(
                              margin: const EdgeInsets.only(top: 5),
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(color: AppColors.warn, shape: BoxShape.circle),
                            ),
                            const SizedBox(width: 10),
                            Expanded(child: Text(a, style: const TextStyle(height: 1.5))),
                          ]),
                        ),
                      if (alerts.length > 8)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text('و ${alerts.length - 8} أخرى', style: TextStyle(color: AppColors.muted, fontSize: 12)),
                        ),
                    ],
                  ),
          ),
          _Announcements(app: app),
        ],
      ),
    );
  }
}

/// One short fade-and-rise when the screen first appears. Nothing loops, and
/// nothing moves once the teacher starts reading.
class _Enter extends StatelessWidget {
  final Widget child;
  const _Enter({required this.child});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
      builder: (c, t, w) => Opacity(
        opacity: t,
        child: Transform.translate(offset: Offset(0, (1 - t) * 10), child: w),
      ),
      child: child,
    );
  }
}

class _Hero extends StatelessWidget {
  final String name;
  final String line;
  final List<(String, String)> stats;
  const _Hero({required this.name, required this.line, required this.stats});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [Color(0xFF06639E), Color(0xFF0A7BA6), Color(0xFF1AB5A0)],
        ),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(
          name.isEmpty ? 'اسم المقياس' : name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w800, height: 1.3),
        ),
        if (line.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(line, style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 12.5)),
        ],
        const SizedBox(height: 16),
        Row(children: [
          for (var i = 0; i < stats.length; i++) ...[
            if (i > 0)
              Container(
                width: 1,
                height: 26,
                margin: const EdgeInsets.symmetric(horizontal: 9),
                color: Colors.white.withValues(alpha: 0.25),
              ),
            // Flexible so a longer label («معدل الدفعة») shrinks instead of
            // overflowing the hero on a narrow screen.
            Flexible(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(
                  stats[i].$2,
                  style: numStyle(size: 19, weight: FontWeight.w800, color: Colors.white),
                ),
                // Two lines: «نقاط المراقبة المستمرة» is a long name for a
                // third of the hero, and cutting it to «نقاط الأعمال المو…»
                // would hide the number's own name.
                Text(stats[i].$1,
                    maxLines: 2,
                    style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.85),
                        fontSize: 10.5,
                        height: 1.2)),
              ]),
            ),
          ],
        ]),
      ]),
    );
  }
}

/// How many groups this teacher actually holds for this module and year. The
/// number comes from his own assignment, the same document the أفواج screen
/// reads; with no assignment it says «—» rather than a zero that would look
/// like a real count.
class _GroupsCount extends StatefulWidget {
  final String code;
  final String year;
  const _GroupsCount({required this.code, required this.year});

  @override
  State<_GroupsCount> createState() => _GroupsCountState();
}

class _GroupsCountState extends State<_GroupsCount> {
  int? _count;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (widget.code.isEmpty) return;
    try {
      final uid = currentUid ?? '';
      if (uid.isEmpty) throw StateError('no session');
      final g = await newAssignmentService().myGroups(widget.code, yearKeyOf(widget.year), uid);
      if (mounted) setState(() => _count = g.length);
    } catch (_) {
      // No assignment, no session or no network: fall through to the roster.
    }
    if (!mounted || (_count != null && _count! > 0)) return;
    // The groups this module actually holds are the ones his students are in.
    // Without that the card was the only empty one on the dashboard, and a
    // dash where every other card has a number reads as a broken card rather
    // than as an answer. It still says «—» when the roster has no groups at
    // all, which is the only case where there is genuinely nothing to count.
    try {
      final snap = context.read<AppState>().snap;
      final keys = <String>{};
      for (final st in snap.students) {
        final k = studentGroupKeyOf(st.group);
        if (k.isNotEmpty) keys.add(k);
      }
      if (keys.isNotEmpty) setState(() => _count = keys.length);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return _Kpi(
      label: 'عدد الأفواج',
      value: _count == null ? "—" : "$_count",
      icon: Icons.workspaces_outline,
      tint: const Color(0xFF06639E),
    );
  }
}

class _Kpi extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color tint;
  const _Kpi({required this.label, required this.value, required this.icon, required this.tint});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(24),
        boxShadow: AppColors.cardShadow,
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: tint.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(9)),
            child: Icon(icon, size: 17, color: tint),
          ),
          const Spacer(),
          Text(
            value,
            style: numStyle(size: 22, weight: FontWeight.w800),
          ),
        ]),
        const SizedBox(height: 8),
        Text(label, style: TextStyle(color: AppColors.muted, fontSize: 12.5)),
      ]),
    );
  }
}

/// A surface card with a title row. Same white, thin border and 14 radius as
/// the rest of the app, with the spacing the premium screens used.
class _Card extends StatelessWidget {
  final String title;
  final String? hint;
  final String? badge;
  final Color? accent;
  final IconData? icon;
  final Widget? trailing;
  final Widget child;
  const _Card({required this.title, required this.child, this.hint, this.badge, this.accent, this.icon, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(24),
        boxShadow: AppColors.cardShadow,
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          DsIconTile(icon ?? Icons.insights_outlined, tint: accent ?? Ds.teal, size: 42),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title,
                  style: TextStyle(
                      fontFamily: Ds.fontFamily, fontSize: 15.5, fontWeight: FontWeight.w800, color: Ds.ink)),
              if (hint != null) ...[
                const SizedBox(height: 3),
                Text(hint!,
                    style: TextStyle(fontFamily: Ds.fontFamily, color: Ds.muted, fontSize: 11.5)),
              ],
            ]),
          ),
          if (badge != null)
            DsPill(badge!, color: (accent ?? Ds.teal).withValues(alpha: 0.12)),
          ?trailing,
        ]),
        const SizedBox(height: 12),
        child,
      ]),
    );
  }
}

class _Chart extends StatelessWidget {
  final List<double> means;
  const _Chart({required this.means});

  static const labels = ['بحوث (6)', 'امتحان 1 (5)', 'امتحان 2 (5)', 'مشاركة (2)', 'حضور (2)'];

  @override
  Widget build(BuildContext context) {
    return BarChart(
      BarChartData(
        maxY: 6,
        minY: 0,
        alignment: BarChartAlignment.spaceAround,
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: 2,
          getDrawingHorizontalLine: (v) => FlLine(color: AppColors.border.withValues(alpha: 0.7), strokeWidth: 1),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 26,
              interval: 2,
              getTitlesWidget: (v, m) => Text(v.toInt().toString(), style: numStyle(size: 10.5, color: AppColors.muted)),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 34,
              getTitlesWidget: (v, m) => Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  labels[v.toInt()],
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 9.5, color: AppColors.muted, height: 1.25),
                ),
              ),
            ),
          ),
        ),
        barTouchData: BarTouchData(
          touchTooltipData: BarTouchTooltipData(
            getTooltipItem: (g, gi, rod, ri) => BarTooltipItem(
              Calc.fmt(rod.toY),
              numStyle(size: 12, weight: FontWeight.w700, color: Colors.white),
            ),
          ),
        ),
        barGroups: [
          for (var i = 0; i < means.length; i++)
            BarChartGroupData(x: i, barRods: [
              BarChartRodData(
                toY: means[i],
                width: 20,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(7)),
                gradient: const LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [Color(0xFF06639E), Color(0xFF1AB5A0)],
                ),
                backDrawRodData: BackgroundBarChartRodData(
                  show: true,
                  toY: 6,
                  color: AppColors.soft,
                ),
              ),
            ]),
        ],
      ),
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeOutCubic,
    );
  }
}

class _Announcements extends StatelessWidget {
  final AppState app;
  const _Announcements({required this.app});

  Future<void> _add(BuildContext context) async {
    final ctl = TextEditingController();
    final text = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('إعلان جديد'),
        content: TextField(controller: ctl, maxLines: 3, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(c, ctl.text.trim()), child: const Text('نشر')),
        ],
      ),
    );
    if (text == null || text.isEmpty) return;
    final now = DateTime.now();
    final d = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    await app.store.saveCourse(app.course.copyWith(
      announcements: [Announcement(text, d), ...app.course.announcements],
    ));
    if (context.mounted) toast(context, 'تم النشر. اضغط «تحديث بوابة الطلبة» في الإعدادات ليراه الطلبة.');
  }

  @override
  Widget build(BuildContext context) {
    final list = app.course.announcements;
    return _Card(
      icon: Icons.campaign_outlined,
      title: 'الإعلانات',
      badge: list.isEmpty ? null : '${list.length}',
      trailing: IconButton(
        icon: const Icon(Icons.add_circle_outline, size: 22),
        color: AppColors.primary,
        onPressed: () => _add(context),
      ),
      child: list.isEmpty
          ? Text('لا توجد إعلانات', style: TextStyle(color: AppColors.muted))
          : Column(children: [
              for (var i = 0; i < list.length && i < 5; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(list[i].text, style: const TextStyle(height: 1.5)),
                        const SizedBox(height: 5),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.soft,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(list[i].date, style: numStyle(size: 11, color: AppColors.muted)),
                        ),
                      ]),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, size: 18),
                      color: AppColors.muted,
                      onPressed: () async {
                        if (!await confirmDialog(context, 'حذف هذا الإعلان؟', ok: 'حذف', danger: true)) return;
                        final copy = [...list]..removeAt(i);
                        await app.store.saveCourse(app.course.copyWith(announcements: copy));
                      },
                    ),
                  ]),
                ),
            ]),
    );
  }
}
