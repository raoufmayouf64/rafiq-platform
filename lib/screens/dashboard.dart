import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../calc.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final s = app.snap;
    if (app.loading) return const LoadingList();
    final att = Calc.classAttendance(s);
    final avg = Calc.classAverage(s);
    final means = Calc.criteriaMeans(s);
    final alerts = Calc.alerts(s);
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Text(s.course.name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
        const SizedBox(height: 2),
        Text(
          [s.course.level, s.course.semester].where((e) => e.isNotEmpty).join(' · '),
          style: const TextStyle(color: AppColors.muted),
        ),
        const SizedBox(height: 12),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.9,
          children: [
            Kpi(label: 'الطلبة المسجلون', value: '${s.students.length}', icon: Icons.groups_outlined),
            Kpi(
                label: 'نسبة الحضور',
                value: att == null ? '—' : '${(att * 100).round()}%',
                icon: Icons.fact_check_outlined),
            Kpi(label: 'معدل الدفعة', value: Calc.fmt(avg), icon: Icons.grade_outlined),
            Kpi(label: 'الحصص المنجزة', value: '${s.sessions.length}', icon: Icons.event_available_outlined),
          ],
        ),
        const SizedBox(height: 12),
        Panel(
          title: 'المعايير الخمسة مرجّحة (مساهمة كل معيار في المعدل)',
          child: SizedBox(
            height: 190,
            child: s.students.isEmpty
                ? const Center(child: Text('لا توجد بيانات بعد', style: TextStyle(color: AppColors.muted)))
                : _Chart(means: means),
          ),
        ),
        Panel(
          title: 'تنبيهات',
          child: alerts.isEmpty
              ? const Text('لا توجد تنبيهات حالياً', style: TextStyle(color: AppColors.muted))
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final a in alerts.take(8))
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(children: [
                          const Icon(Icons.error_outline, size: 16, color: AppColors.warn),
                          const SizedBox(width: 8),
                          Expanded(child: Text(a)),
                        ]),
                      ),
                    if (alerts.length > 8)
                      Text('و ${alerts.length - 8} أخرى', style: const TextStyle(color: AppColors.muted)),
                  ],
                ),
        ),
        _Announcements(app: app),
      ],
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
        gridData: const FlGridData(show: true, drawVerticalLine: false),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 28,
              interval: 2,
              getTitlesWidget: (v, m) => Text(v.toInt().toString(), style: numStyle(size: 11, color: AppColors.muted)),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (v, m) => Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(labels[v.toInt()], style: const TextStyle(fontSize: 10, color: AppColors.muted)),
              ),
            ),
          ),
        ),
        barGroups: [
          for (var i = 0; i < means.length; i++)
            BarChartGroupData(x: i, barRods: [
              BarChartRodData(
                toY: means[i] * Calc.criteriaWeights[i] / 20,
                color: AppColors.primary,
                width: 22,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
              ),
            ]),
        ],
      ),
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
    return Panel(
      title: 'الإعلانات',
      trailing: IconButton(icon: const Icon(Icons.add), onPressed: () => _add(context)),
      child: list.isEmpty
          ? const Text('لا توجد إعلانات', style: TextStyle(color: AppColors.muted))
          : Column(children: [
              for (var i = 0; i < list.length && i < 5; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(list[i].text),
                        Text(list[i].date, style: numStyle(size: 12, color: AppColors.muted)),
                      ]),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, size: 18),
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
