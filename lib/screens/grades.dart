import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../calc.dart';
import '../excel_io.dart';
import '../minutes.dart';
import '../models.dart';
import '../structure.dart';
import '../theme.dart';
import '../widgets.dart';
import 'minutes_page.dart';
import 'notes_sheet.dart';
import 'students.dart' show GroupBucket, GroupHeading, groupBuckets;

/// The scale of each criterion, so a cell can say «1.00 من 6» on its own.
const criterionMax = {'بحوث': 6.0, 'امتحان 1': 5.0, 'امتحان 2': 5.0, 'مشاركة': 2.0, 'حضور': 2.0};

class GradesScreen extends StatefulWidget {
  final Widget? drawer;
  const GradesScreen({super.key, this.drawer});
  @override
  State<GradesScreen> createState() => _GradesScreenState();
}

class _GradesScreenState extends State<GradesScreen> {
  bool byAverage = false;

  Future<void> _edit(BuildContext context, AppState app, Student st) async {
    final g = app.view.grades[st.id] ?? const ManualGrades();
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
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(18, 12, 18, 18 + MediaQuery.of(ctx).viewInsets.bottom),
        child: Form(
          key: key,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(2)),
                ),
              ),
              Text(st.fullName, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              const SizedBox(height: 3),
              Text('نقاط الحضور: ${Calc.attendanceNote(app.view, st.id)}',
                  style: TextStyle(color: AppColors.muted, fontSize: 12.5)),
              const SizedBox(height: 2),
              Text('نقاط المراقبة المستمرة: ${Calc.fmt(Calc.average(app.view, st.id))} من 20',
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              // A sentence the student will read on his own screen.
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8)),
                  onPressed: () => showModalBottomSheet<void>(
                    context: ctx,
                    isScrollControlled: true,
                    builder: (_) => NotesSheet(student: st, portalCode: app.course.portalCode),
                  ),
                  icon: const Icon(Icons.sticky_note_2_outlined, size: 18),
                  label: const Text('ملاحظة للطالب'),
                ),
              ),
              const SizedBox(height: 6),
              for (var i = 0; i < 4; i++) ...[
                TextFormField(
                  controller: c[i],
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(labelText: '${labels[i]} (من ${maxima[i]})'),
                  validator: (v) => validate(i, v),
                ),
                const SizedBox(height: 10),
              ],
              const SizedBox(height: 8),
              Row(children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      side: BorderSide(color: AppColors.border),
                    ),
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('إلغاء'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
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
                ),
              ]),
            ]),
          ),
        ),
      ),
    );
  }

  /// One محضر per فوج, which is how it is filed: pick the group, then read
  /// the sheet before it leaves the phone.
  Future<void> _openMinutes(Snapshot s) async {
    final groups = Minutes.groupsOf(s);
    if (groups.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('أضف الطلبة أولاً باش يتولّد المحضر.')),
      );
      return;
    }
    var group = groups.length == 1 ? groups.first : '';
    if (group.isEmpty) {
      group = await showModalBottomSheet<String>(
            context: context,
            builder: (c) => SafeArea(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 14, 16, 6),
                  child: Text('اختر الفوج', style: TextStyle(fontWeight: FontWeight.w700)),
                ),
                for (final g in groups)
                  ListTile(
                    leading: const Icon(Icons.groups_outlined),
                    title: Text(g),
                    onTap: () => Navigator.pop(c, g),
                  ),
              ]),
            ),
          ) ??
          '';
      if (group.isEmpty) return;
    }
    if (!mounted) return;
    final structure = await StructureSource.load();
    if (!mounted) return;
    final course = s.course;
    final minutes = Minutes(
      snap: s,
      course: course,
      structure: structure,
      teacherName: course.profName.isEmpty ? 'الأستاذ' : course.profName,
      date: DateTime.now(),
      group: group,
    );
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => MinutesScreen(minutes: minutes, onShare: shareBytes),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final s = app.view;
    final list = [...s.students];
    if (byAverage) {
      list.sort((a, b) => (Calc.average(s, b.id) ?? -1).compareTo(Calc.average(s, a.id) ?? -1));
    }
    // Grouped under their group's heading, never one flat list. The sort
    // inside each group is the one he chose above.
    final shown = groupBuckets(list);
    final rows = <Object>[];
    for (final b in shown) {
      rows.add(b);
      rows.addAll(b.students);
    }
    return Scaffold(
      drawer: widget.drawer,
      appBar: AppBar(
        title: const Text('علامة المراقبة المستمرة'),
        actions: [
          IconButton(
            tooltip: byAverage ? 'ترتيب برقم التسجيل' : 'ترتيب بالنقاط',
            icon: Icon(byAverage ? Icons.format_list_numbered : Icons.leaderboard_outlined),
            onPressed: () => setState(() => byAverage = !byAverage),
          ),
          IconButton(
            tooltip: 'تصدير Excel',
            icon: const Icon(Icons.download_outlined),
            onPressed: () => shareBytes(gradesXlsx(s), 'grades.xlsx'),
          ),
          IconButton(
            tooltip: 'محضر النقاط',
            icon: const Icon(Icons.description_outlined),
            onPressed: () => _openMinutes(s),
          ),
        ],
      ),
      body: app.loading
          ? const LoadingList()
          : s.students.isEmpty
              ? const EmptyState(icon: Icons.grade_outlined, text: 'أضف الطلبة أولاً من تبويب «الطلبة».')
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                  itemCount: rows.length + 1,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (c, i) {
                    if (i == 0) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Row(children: [
                          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Row(children: [
                              Text('الدفعة', style: TextStyle(color: AppColors.muted, fontSize: 12.5)),
                              const SizedBox(width: 6),
                              Text('${list.length}', style: numStyle(size: 12.5, weight: FontWeight.w700)),
                            ]),
                            const SizedBox(height: 2),
                            Text('الرقم الكبير: نقاط المراقبة المستمرة من 20',
                                style: TextStyle(color: AppColors.muted, fontSize: 11)),
                          ]),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.10),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              byAverage ? 'مرتّب بالنقاط' : 'مرتّب برقم التسجيل',
                              style: TextStyle(fontSize: 11.5, color: AppColors.primary, fontWeight: FontWeight.w600),
                            ),
                          ),
                        ]),
                      );
                    }
                    final row = rows[i - 1];
                    if (row is GroupBucket) return GroupHeading(bucket: row);
                    final st = row as Student;
                    final g = s.grades[st.id] ?? const ManualGrades();
                    final avg = Calc.average(s, st.id);
                    final label = Calc.statusLabel(avg);
                    final tone = statusColor(label);
                    // Named in full: «ا1» and «ا2» at this size read as noise.
                    final marks = [
                      ('بحوث', g.research),
                      ('امتحان 1', g.exam1),
                      ('امتحان 2', g.exam2),
                      ('مشاركة', g.participation),
                      ('حضور', Calc.attendancePoints(s, st.id)),
                    ];
                    return InkWell(
                      onTap: () => _edit(context, app, st),
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(24),
                          boxShadow: AppColors.cardShadow,
                        ),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Row(children: [
                            Expanded(
                              child: Text(st.fullName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5)),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: tone.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(label, style: TextStyle(fontSize: 11, color: tone, fontWeight: FontWeight.w700)),
                            ),
                            const SizedBox(width: 10),
                            Text(Calc.fmt(avg), style: numStyle(size: 19, weight: FontWeight.w800)),
                          ]),
                          const SizedBox(height: 10),
                          Row(children: [
                            for (final m in marks)
                              Expanded(
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Text(m.$1,
                                      maxLines: 2,
                                      style: TextStyle(fontSize: 10, height: 1.15, color: AppColors.muted)),
                                  const SizedBox(height: 2),
                                  Text(Calc.fmt(m.$2), style: numStyle(size: 12.5, weight: FontWeight.w600)),
                                  // The scale, so a cell reads as «1.00 من 6» like the
                                  // student's own card does.
                                  Text('من ${Calc.fmt(criterionMax[m.$1] ?? 0)}',
                                      style: TextStyle(fontSize: 9.5, height: 1.2, color: AppColors.muted)),
                                ]),
                              ),
                          ]),
                        ]),
                      ),
                    );
                  },
                ),
    );
  }
}
