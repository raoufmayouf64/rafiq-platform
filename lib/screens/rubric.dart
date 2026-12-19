import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

double? rubricTotal(List<double?> scores) {
  if (!scores.any((e) => e != null)) return null;
  return scores.fold<double>(0, (a, b) => a + (b ?? 0));
}

/// True when a saved breakdown holds a score other than 0 or 1 (saved by the
/// earlier build that allowed half points). The mark itself is left alone.
bool hasFractionalScores(Research r) => r.scores.any((e) => e != null && e != 0 && e != 1);

String _fmt(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

/// Saves a research mark (out of 6) on the team's research and passes it to
/// every team member's grades. Rubric scores are kept only while they still
/// add up to the mark, so a manual mark never leaves a stale breakdown.
void applyResearchMark(AppState app, Research r, double? mark, {List<double?>? scores}) {
  final sc = scores ?? r.scores;
  final keep = scores != null || (rubricTotal(sc) != null && rubricTotal(sc) == mark);
  final updated = r.copyWith(
    mark: mark,
    status: mark != null ? ResStatus.graded : r.status,
    scores: keep ? sc : const <double?>[],
  );
  app.store.saveCourse(app.course.copyWith(researches: [
    for (final x in app.course.researches) x.id == r.id ? updated : x
  ]));
  for (final sid in r.studentIds) {
    final g = app.view.grades[sid] ?? const ManualGrades();
    app.store.saveGrades(sid, g.copyWith(research: mark));
  }
}

/// Grade one research with the course's six criteria (1 point each).
Future<void> showRubricGradeSheet(BuildContext context, AppState app, Research r) {
  final crit = app.course.rubric;
  final scores = List<double?>.generate(crit.length, (i) => i < r.scores.length && (r.scores[i] == 0 || r.scores[i] == 1) ? r.scores[i] : null);
  final review = hasFractionalScores(r);
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    builder: (ctx) => StatefulBuilder(builder: (ctx, setS) {
      final total = scores.fold<double>(0, (a, b) => a + (b ?? 0));
      return SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, 16, 16, 12 + MediaQuery.of(ctx).viewInsets.bottom),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('تقييم البحث بالمعايير', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 2),
            Text(r.title.isEmpty ? 'بحث' : r.title, style: TextStyle(color: AppColors.muted)),
            if (review)
              Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text('هذا التقييم محفوظ بنصف نقطة من نسخة سابقة. راجعه واختر 0 أو 1 لكل معيار. علامة البحث الحالية لم تتغير.',
                    key: ValueKey('rb-review'), style: TextStyle(color: AppColors.warn, fontSize: 13)),
              ),
            const SizedBox(height: 10),
            Flexible(
              child: SingleChildScrollView(
                child: Column(children: [
                  for (var i = 0; i < crit.length; i++)
                    Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Expanded(child: Text(crit[i].title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14))),
                          Text('(${_fmt(kRubricPoints)} نقطة)', style: TextStyle(color: AppColors.muted, fontSize: 12)),
                        ]),
                        if (crit[i].desc.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 2, bottom: 6),
                            child: Text(crit[i].desc, style: TextStyle(color: AppColors.muted, fontSize: 12.5)),
                          ),
                        Row(children: [
                          for (final v in const [0.0, 1.0]) ...[
                            ChoiceChip(
                              key: ValueKey('rb-$i-${_fmt(v)}'),
                              label: Text(_fmt(v)),
                              selected: scores[i] == v,
                              onSelected: (_) => setS(() => scores[i] = v),
                            ),
                            const SizedBox(width: 8),
                          ],
                        ]),
                      ]),
                    ),
                ]),
              ),
            ),
            const SizedBox(height: 4),
            Row(children: [
              Text('المجموع: ${_fmt(total)} / ${_fmt(kRubricPoints * crit.length)}',
                  key: const ValueKey('rb-total'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.primary)),
              const Spacer(),
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
              const SizedBox(width: 8),
              FilledButton(
                key: const ValueKey('rb-save'),
                onPressed: scores.any((e) => e == null)
                    ? null
                    : () {
                        applyResearchMark(app, r, total, scores: scores);
                        Navigator.pop(ctx);
                        toast(context, 'تم حفظ التقييم وتمرير العلامة إلى النقاط');
                      },
                child: const Text('حفظ'),
              ),
            ]),
            if (scores.any((e) => e == null))
              Padding(
                padding: EdgeInsets.only(top: 4),
                child: Text('اختر قيمة لكل معيار قبل الحفظ.', style: TextStyle(color: AppColors.muted, fontSize: 12)),
              ),
          ]),
        ),
      );
    }),
  );
}

/// Edit the wording of the criteria (the points stay 1 each).
Future<void> showRubricEditSheet(BuildContext context, AppState app) {
  final crit = app.course.rubric;
  final t = [for (final c in crit) TextEditingController(text: c.title)];
  final d = [for (final c in crit) TextEditingController(text: c.desc)];
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 16, 16, 12 + MediaQuery.of(ctx).viewInsets.bottom),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('معايير تقييم البحوث', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          const SizedBox(height: 2),
          Text('كل معيار بنقطة واحدة، والمجموع ${_fmt(kRubricPoints * crit.length)} نقاط هو علامة البحث.',
              style: TextStyle(color: AppColors.muted, fontSize: 12.5)),
          const SizedBox(height: 10),
          Flexible(
            child: SingleChildScrollView(
              child: Column(children: [
                for (var i = 0; i < crit.length; i++) ...[
                  TextField(key: ValueKey('rt-$i'), controller: t[i], decoration: InputDecoration(labelText: 'المعيار ${i + 1}')),
                  const SizedBox(height: 6),
                  TextField(key: ValueKey('rd-$i'), controller: d[i], decoration: const InputDecoration(labelText: 'الوصف')),
                  const SizedBox(height: 14),
                ],
              ]),
            ),
          ),
          Row(children: [
            TextButton(
              onPressed: () {
                for (var i = 0; i < crit.length; i++) {
                  t[i].text = kDefaultRubric[i].title;
                  d[i].text = kDefaultRubric[i].desc;
                }
              },
              child: const Text('الافتراضي'),
            ),
            const Spacer(),
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
            const SizedBox(width: 8),
            FilledButton(
              key: const ValueKey('rt-save'),
              onPressed: () {
                if (t.any((c) => c.text.trim().isEmpty)) {
                  toast(ctx, 'عنوان المعيار مطلوب');
                  return;
                }
                app.store.saveCourse(app.course.copyWith(rubric: [
                  for (var i = 0; i < crit.length; i++) RubricItem(t[i].text.trim(), d[i].text.trim())
                ]));
                Navigator.pop(ctx);
                toast(context, 'تم حفظ المعايير');
              },
              child: const Text('حفظ'),
            ),
          ]),
        ]),
      ),
    ),
  );
}
