import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../calc.dart';
import '../excel_io.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

/// Research topics: the teacher enters the titles, distributes them
/// automatically over the students of each فوج, and edits any assignment.
/// Layout is sectioned: titles (collapsible), distribution actions and
/// summary, then the groups as collapsible cards.
class ResearchScreen extends StatefulWidget {
  const ResearchScreen({super.key});
  @override
  State<ResearchScreen> createState() => _ResearchScreenState();
}

class _ResearchScreenState extends State<ResearchScreen> {
  final titlesCtl = TextEditingController();
  bool initialized = false;

  @override
  void dispose() {
    titlesCtl.dispose();
    super.dispose();
  }

  static List<String> parseTitles(String text) => [
        for (final l in text.split('\n'))
          if (l.trim().isNotEmpty) l.trim(),
      ];

  Future<void> _saveTitles(AppState app) async {
    await app.store.saveCourse(app.course.copyWith(researchTitles: parseTitles(titlesCtl.text)));
    if (mounted) toast(context, 'تم حفظ العناوين');
  }

  Future<void> _distribute(AppState app) async {
    final plan = Calc.distributeTitles(app.snap);
    if (plan.isEmpty) return;
    if (!await confirmDialog(
      context,
      'التوزيع التلقائي يعيّن عنواناً لكل طالب داخل فوجه بالتناوب، ويستبدل التعديلات اليدوية. متابعة؟',
      ok: 'توزيع',
    )) {
      return;
    }
    var changed = 0;
    for (final st in app.students) {
      final idx = plan[st.id]!;
      if (idx != st.researchIndex) {
        changed++;
        await app.store.saveStudent(st.copyWith(researchIndex: idx));
      }
    }
    if (mounted) {
      toast(context, changed == 0 ? 'التوزيع الحالي مطابق للتلقائي.' : 'تم التوزيع: $changed تعييناً');
    }
  }

  Future<void> _import(BuildContext context, AppState app) async {
    final f = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: ['xlsx']);
    if (f == null || f.path == null) return;
    final p = parseResearch(await File(f.path!).readAsBytes(), app.snap);
    if (!context.mounted) return;
    if (p.assigns.isEmpty) {
      toast(context, p.problems.isEmpty
          ? 'لم أجد تعيينات في الملف. الصيغة: «رقم التسجيل» ثم «العنوان».'
          : p.problems.first);
      return;
    }
    final ok = await showDialog<bool>(context: context, builder: (_) => ResearchPreview(p: p));
    if (ok != true || !context.mounted) return;
    final byId = {for (final st in app.students) st.id: st};
    final changed = p.assigns.where((a) => a.changed).toList();
    if (changed.isEmpty) {
      toast(context, 'لا جديد في الملف، التعيينات مطابقة.');
      return;
    }
    toast(context, 'تم استيراد التعيينات: ${changed.length} تعديلاً');
    unawaited(Future.wait([
      for (final a in changed)
        app.store.saveStudent(byId[a.studentId]!.copyWith(researchIndex: a.researchIndex)),
    ]).catchError((Object e) {
      if (context.mounted) toast(context, 'تعذر حفظ بعض التعديلات على الخادم ($e)');
      return <void>[];
    }));
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final titles = app.course.researchTitles;
    if (!initialized) {
      titlesCtl.text = titles.join('\n');
      initialized = true;
    }
    final groups = <String, List<Student>>{};
    for (final st in app.students) {
      groups.putIfAbsent(st.group, () => []).add(st);
    }
    final groupNames = groups.keys.toList()..sort();
    for (final list in groups.values) {
      list.sort((a, b) => a.regNo.compareTo(b.regNo));
    }
    bool assigned(Student st) => st.researchIndex >= 0 && st.researchIndex < titles.length;
    final assignedCount = app.students.where(assigned).length;
    final perTitle = List<int>.filled(titles.length, 0);
    for (final st in app.students) {
      if (assigned(st)) perTitle[st.researchIndex]++;
    }
    return Scaffold(
      appBar: AppBar(title: const Text('مواضيع البحوث')),
      body: ListView(padding: const EdgeInsets.all(14), children: [
        // Section 1: the titles, collapsed once saved.
        _SectionTile(
          key: const PageStorageKey('research-titles'),
          icon: Icons.format_list_bulleted,
          title: 'العناوين',
          subtitle: titles.isEmpty ? 'أدخل عناوين البحوث' : '${titles.length} عنواناً محفوظاً',
          initiallyExpanded: titles.isEmpty,
          children: [
            const Text('عنوان في كل سطر. العدد حر، نحو 12 عنواناً عادةً.',
                style: TextStyle(color: AppColors.muted, fontSize: 13)),
            const SizedBox(height: 8),
            TextField(
              controller: titlesCtl,
              maxLines: 8,
              decoration: const InputDecoration(hintText: '…'),
            ),
            const SizedBox(height: 10),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: FilledButton(onPressed: () => _saveTitles(app), child: const Text('حفظ العناوين')),
            ),
            if (titles.isNotEmpty && app.students.isNotEmpty) ...[
              const SizedBox(height: 6),
              const Divider(),
              const Text('التعيينات لكل عنوان',
                  style: TextStyle(color: AppColors.muted, fontSize: 12, fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              for (var i = 0; i < titles.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(children: [
                    Expanded(
                      child: Text(titles[i],
                          overflow: TextOverflow.ellipsis, maxLines: 1, style: const TextStyle(fontSize: 13)),
                    ),
                    Text('${perTitle[i]}',
                        style: numStyle(
                            size: 13,
                            color: perTitle[i] == 0 ? AppColors.muted : AppColors.text,
                            weight: FontWeight.w700)),
                  ]),
                ),
            ],
          ],
        ),
        // Section 2: distribution actions and compact summary.
        Panel(
          title: 'التوزيع',
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Wrap(spacing: 8, runSpacing: 6, children: [
              _StatChip('معيّن: $assignedCount', AppColors.good),
              _StatChip(
                'غير معيّن: ${app.students.length - assignedCount}',
                assignedCount == app.students.length ? AppColors.muted : AppColors.warn,
              ),
              _StatChip('${titles.length} عنواناً', AppColors.primary),
            ]),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: titles.isEmpty || app.students.isEmpty ? null : () => _distribute(app),
              icon: const Icon(Icons.auto_awesome_outlined, size: 18),
              label: const Text('توزيع تلقائي على الأفواج'),
            ),
            const SizedBox(height: 6),
            const Text(
              'كل طالب يأخذ عنواناً واحداً بالتناوب داخل فوجه حسب رقم التسجيل؛ إن كان الطلبة أكثر من العناوين تتكرر العناوين داخل الفوج.',
              style: TextStyle(color: AppColors.muted, fontSize: 12),
            ),
            const SizedBox(height: 10),
            const Divider(),
            const SizedBox(height: 6),
            Row(children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: titles.isEmpty || app.students.isEmpty ? null : () => _import(context, app),
                  icon: const Icon(Icons.upload_file_outlined, size: 18),
                  label: const Text('استيراد Excel'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: app.students.isEmpty
                      ? null
                      : () => shareBytes(researchXlsx(app.snap), 'research_topics.xlsx'),
                  icon: const Icon(Icons.download_outlined, size: 18),
                  label: const Text('تصدير Excel'),
                ),
              ),
            ]),
          ]),
        ),
        // Section 3: the groups.
        if (app.students.isEmpty)
          const EmptyState(icon: Icons.groups_outlined, text: 'أضف الطلبة أولاً من تبويب «الطلبة».')
        else ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 2, 4, 8),
            child: Row(children: [
              const Text('الأفواج', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
              const SizedBox(width: 8),
              Expanded(
                child: Text('اضغط على فوج لعرض طلبته وتعديل التعيينات',
                    style: const TextStyle(color: AppColors.muted, fontSize: 12),
                    overflow: TextOverflow.ellipsis),
              ),
            ]),
          ),
          for (final g in groupNames)
            _SectionTile(
              key: PageStorageKey('research-group-$g'),
              icon: Icons.groups_outlined,
              title: g.isEmpty ? 'بلا فوج' : g,
              subtitle: '${groups[g]!.where(assigned).length}/${groups[g]!.length} معيّن',
              initiallyExpanded: groups[g]!.any((st) => !assigned(st)),
              children: [
                for (final st in groups[g]!)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(st.fullName, style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14)),
                          Text(st.regNo, style: numStyle(size: 11, color: AppColors.muted)),
                        ]),
                      ),
                      const SizedBox(width: 10),
                      SizedBox(
                        width: 180,
                        child: DropdownButtonFormField<int>(
                          key: ValueKey('${st.id}-${st.researchIndex}-${titles.length}'),
                          initialValue:
                              st.researchIndex >= 0 && st.researchIndex < titles.length ? st.researchIndex : -1,
                          isExpanded: true,
                          decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: 10)),
                          items: [
                            const DropdownMenuItem(value: -1, child: Text('—', overflow: TextOverflow.ellipsis)),
                            for (var i = 0; i < titles.length; i++)
                              DropdownMenuItem(
                                value: i,
                                child: Text(titles[i], overflow: TextOverflow.ellipsis, maxLines: 1),
                              ),
                          ],
                          onChanged: (v) {
                            if (v != null) app.store.saveStudent(st.copyWith(researchIndex: v));
                          },
                        ),
                      ),
                    ]),
                  ),
              ],
            ),
        ],
      ]),
    );
  }
}

/// A Panel-styled collapsible section.
class _SectionTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool initiallyExpanded;
  final List<Widget> children;
  const _SectionTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.initiallyExpanded,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: AppColors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            key: key,
            initiallyExpanded: initiallyExpanded,
            leading: Icon(icon, color: AppColors.primary),
            title: Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            subtitle: Text(subtitle, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
            childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
            children: children,
          ),
        ),
      ),
    );
  }
}

class _StatChip extends StatelessWidget {
  final String label;
  final Color color;
  const _StatChip(this.label, this.color);

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: color)),
      );
}

/// Preview of a parsed research-assignments import: what matches, what
/// changes, and what was skipped, before anything is written.
class ResearchPreview extends StatelessWidget {
  final ResearchParse p;
  const ResearchPreview({super.key, required this.p});

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('استيراد تعيينات البحوث'),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('طلبة مطابقون: ${p.matchedStudents}'),
          Text('أسطر فيها عنوان: ${p.rowsWithTitle}'),
          Text('تعديلات ستُطبق: ${p.changedCells}',
              style: const TextStyle(fontWeight: FontWeight.w700)),
          if (p.problems.isNotEmpty) ...[
            const SizedBox(height: 10),
            const Text('ملاحظات:', style: TextStyle(color: AppColors.muted, fontSize: 13)),
            const SizedBox(height: 4),
            for (final pr in p.problems.take(6))
              Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Text(pr, style: const TextStyle(fontSize: 12, color: AppColors.warn)),
              ),
            if (p.problems.length > 6)
              Text('و ${p.problems.length - 6} ملاحظات أخرى',
                  style: const TextStyle(fontSize: 12, color: AppColors.muted)),
          ],
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
        FilledButton(
          onPressed: p.changedCells == 0 ? null : () => Navigator.pop(context, true),
          child: const Text('تطبيق'),
        ),
      ],
    );
  }
}
