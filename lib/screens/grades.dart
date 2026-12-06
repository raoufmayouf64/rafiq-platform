import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../calc.dart';
import '../excel_io.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

class GradesScreen extends StatefulWidget {
  final Widget? drawer;
  const GradesScreen({super.key, this.drawer});
  @override
  State<GradesScreen> createState() => _GradesScreenState();
}

class _GradesScreenState extends State<GradesScreen> {
  bool byAverage = false;

  Future<void> _edit(BuildContext context, AppState app, Student st) async {
    final g = app.snap.grades[st.id] ?? const ManualGrades();
    String f(double? v) => v == null ? '' : (v == v.roundToDouble() ? v.toInt().toString() : v.toString());
    final c = [g.research, g.exam1, g.exam2, g.participation]
        .map((v) => TextEditingController(text: f(v)))
        .toList();
    const labels = ['البحوث', 'الامتحان 1', 'الامتحان 2', 'المشاركة'];
    const maxima = [6, 5, 5, 2];
    final key = GlobalKey<FormState>();
    String? validate(int i, String? v) {
      final t = (v ?? '').trim().replaceAll(',', '.');
      if (t.isEmpty) return null;
      final n = double.tryParse(t);
      if (n == null) return 'رقم غير صالح';
      if (!Calc.validGrade(n, maxima[i].toDouble())) return 'بين 0 و ${maxima[i]}';
      return null;
    }

    double? parse(String t) {
      final s = t.trim().replaceAll(',', '.');
      return s.isEmpty ? null : double.parse(s);
    }

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(ctx).viewInsets.bottom),
        child: Form(
          key: key,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(st.fullName, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              Text('نقاط الحضور: ${Calc.fmt(Calc.attendancePoints(app.snap, st.id))} من 2 (تلقائية)',
                  style: const TextStyle(color: AppColors.muted)),
              const SizedBox(height: 12),
              for (var i = 0; i < 4; i++) ...[
                TextFormField(
                  controller: c[i],
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(labelText: '${labels[i]} (من ${maxima[i]})'),
                  validator: (v) => validate(i, v),
                ),
                const SizedBox(height: 10),
              ],
              const SizedBox(height: 6),
              Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: () async {
                    if (!key.currentState!.validate()) return;
                    await app.store.saveGrades(
                      st.id,
                      ManualGrades(
                        research: parse(c[0].text),
                        exam1: parse(c[1].text),
                        exam2: parse(c[2].text),
                        participation: parse(c[3].text),
                      ),
                    );
                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                  child: const Text('حفظ'),
                ),
              ]),
            ]),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final s = app.snap;
    final list = [...s.students];
    if (byAverage) {
      list.sort((a, b) => (Calc.average(s, b.id) ?? -1).compareTo(Calc.average(s, a.id) ?? -1));
    }
    return Scaffold(
      drawer: widget.drawer,
      appBar: AppBar(
        title: const Text('النقاط والمعدلات'),
        actions: [
          IconButton(
            tooltip: byAverage ? 'ترتيب برقم التسجيل' : 'ترتيب بالمعدل',
            icon: Icon(byAverage ? Icons.format_list_numbered : Icons.leaderboard_outlined),
            onPressed: () => setState(() => byAverage = !byAverage),
          ),
          IconButton(
            tooltip: 'تصدير Excel',
            icon: const Icon(Icons.download_outlined),
            onPressed: () => shareBytes(gradesXlsx(s), 'grades.xlsx'),
          ),
        ],
      ),
      body: app.loading
          ? const LoadingList()
          : s.students.isEmpty
              ? const EmptyState(icon: Icons.grade_outlined, text: 'أضف الطلبة أولاً من تبويب «الطلبة».')
              : ListView.separated(
                  padding: const EdgeInsets.only(bottom: 24),
                  itemCount: list.length,
                  separatorBuilder: (_, _) => const Divider(),
                  itemBuilder: (c, i) {
                    final st = list[i];
                    final g = s.grades[st.id] ?? const ManualGrades();
                    final avg = Calc.average(s, st.id);
                    final label = Calc.statusLabel(avg);
                    return ListTile(
                      onTap: () => _edit(context, app, st),
                      title: Text(st.fullName, style: const TextStyle(fontWeight: FontWeight.w500)),
                      subtitle: Text(
                        '${[for (final v in [g.research, g.exam1, g.exam2, g.participation]) Calc.fmt(v)].join(' · ')} · ${Calc.fmt(Calc.attendancePoints(s, st.id))}',
                        style: numStyle(size: 12, color: AppColors.muted),
                      ),
                      trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                        Text(Calc.fmt(avg), style: numStyle(size: 16, weight: FontWeight.w700)),
                        Text(label, style: TextStyle(fontSize: 12, color: statusColor(label), fontWeight: FontWeight.w500)),
                      ]),
                    );
                  },
                ),
    );
  }
}
