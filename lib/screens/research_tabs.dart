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
import 'research.dart' show ResearchPreview;

/// Alternative layout for the research screen: two tabs. «التوزيع» holds
/// the titles editor, the summary and every action; «الأفواج» holds the
/// per-group student lists with their assignment dropdowns.
class ResearchTabsScreen extends StatefulWidget {
  const ResearchTabsScreen({super.key});
  @override
  State<ResearchTabsScreen> createState() => _ResearchTabsScreenState();
}

class _ResearchTabsScreenState extends State<ResearchTabsScreen> {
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
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('مواضيع البحوث'),
          bottom: const TabBar(tabs: [
            Tab(text: 'التوزيع', icon: Icon(Icons.auto_awesome_outlined, size: 18)),
            Tab(text: 'الأفواج', icon: Icon(Icons.groups_outlined, size: 18)),
          ]),
        ),
        body: TabBarView(children: [
          // Tab 1: titles, summary and actions.
          ListView(padding: const EdgeInsets.all(14), children: [
            Panel(
              title: 'العناوين',
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Text('عنوان في كل سطر. العدد حر، نحو 12 عنواناً عادةً.',
                    style: TextStyle(color: AppColors.muted, fontSize: 13)),
                const SizedBox(height: 8),
                TextField(
                  controller: titlesCtl,
                  maxLines: 6,
                  decoration: const InputDecoration(hintText: '…'),
                ),
                const SizedBox(height: 10),
                Row(children: [
                  Text('${titles.length} عنواناً محفوظاً',
                      style: const TextStyle(color: AppColors.muted, fontSize: 13)),
                  const Spacer(),
                  FilledButton(onPressed: () => _saveTitles(app), child: const Text('حفظ العناوين')),
                ]),
              ]),
            ),
            Panel(
              title: 'التوزيع',
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Wrap(spacing: 8, runSpacing: 6, children: [
                  _StatChip('معيّن: $assignedCount', AppColors.good),
                  _StatChip(
                    'غير معيّن: ${app.students.length - assignedCount}',
                    assignedCount == app.students.length ? AppColors.muted : AppColors.warn,
                  ),
                  for (final g in groupNames)
                    _StatChip(
                      '${g.isEmpty ? 'بلا فوج' : g}: ${groups[g]!.where(assigned).length}/${groups[g]!.length}',
                      AppColors.primary,
                    ),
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
            if (titles.isNotEmpty)
              Panel(
                title: 'التعيينات لكل عنوان',
                child: Column(children: [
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
                ]),
              ),
          ]),
          // Tab 2: groups with their assignments.
          app.students.isEmpty
              ? const EmptyState(icon: Icons.groups_outlined, text: 'أضف الطلبة أولاً من تبويب «الطلبة».')
              : ListView(padding: const EdgeInsets.all(14), children: [
                  for (final g in groupNames)
                    Panel(
                      title: g.isEmpty ? 'بلا فوج' : g,
                      trailing: Text(
                        '${groups[g]!.where(assigned).length}/${groups[g]!.length} معيّن',
                        style: const TextStyle(fontSize: 12, color: AppColors.muted),
                      ),
                      child: Column(children: [
                        for (final st in groups[g]!)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(children: [
                              Expanded(
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Text(st.fullName,
                                      style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14)),
                                  Text(st.regNo, style: numStyle(size: 11, color: AppColors.muted)),
                                ]),
                              ),
                              const SizedBox(width: 10),
                              SizedBox(
                                width: 180,
                                child: DropdownButtonFormField<int>(
                                  key: ValueKey('${st.id}-${st.researchIndex}-${titles.length}'),
                                  initialValue: st.researchIndex >= 0 && st.researchIndex < titles.length
                                      ? st.researchIndex
                                      : -1,
                                  isExpanded: true,
                                  decoration:
                                      const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: 10)),
                                  items: [
                                    const DropdownMenuItem(
                                        value: -1, child: Text('—', overflow: TextOverflow.ellipsis)),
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
                      ]),
                    ),
                ]),
        ]),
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
