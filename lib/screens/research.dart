import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../calc.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

/// Research topics: the teacher enters the titles, distributes them
/// automatically over the students of each فوج, and edits any assignment.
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
    return Scaffold(
      appBar: AppBar(title: const Text('مواضيع البحوث')),
      body: ListView(padding: const EdgeInsets.all(14), children: [
        Panel(
          title: 'العناوين',
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('عنوان في كل سطر. العدد حر، نحو 12 عنواناً عادةً.',
                style: TextStyle(color: AppColors.muted, fontSize: 13)),
            const SizedBox(height: 8),
            TextField(
              controller: titlesCtl,
              maxLines: 8,
              decoration: const InputDecoration(hintText: 'موضوع البحث الأول\nموضوع البحث الثاني\n…'),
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
        Row(children: [
          Expanded(
            child: FilledButton.icon(
              onPressed: titles.isEmpty || app.students.isEmpty ? null : () => _distribute(app),
              icon: const Icon(Icons.auto_awesome_outlined, size: 18),
              label: const Text('توزيع تلقائي على الأفواج'),
            ),
          ),
        ]),
        const SizedBox(height: 6),
        const Text(
          'كل طالب يأخذ عنواناً واحداً بالتناوب داخل فوجه حسب رقم التسجيل؛ إن كان الطلبة أكثر من العناوين تتكرر العناوين داخل الفوج.',
          style: TextStyle(color: AppColors.muted, fontSize: 12),
        ),
        const SizedBox(height: 10),
        if (app.students.isEmpty)
          const EmptyState(icon: Icons.groups_outlined, text: 'أضف الطلبة أولاً من تبويب «الطلبة».')
        else
          for (final g in groupNames)
            Panel(
              title: g.isEmpty ? 'بلا فوج' : g,
              child: Column(children: [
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
                          initialValue: st.researchIndex >= 0 && st.researchIndex < titles.length
                              ? st.researchIndex
                              : -1,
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
              ]),
            ),
      ]),
    );
  }
}
