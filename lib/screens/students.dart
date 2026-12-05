import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../excel_io.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

class StudentsScreen extends StatefulWidget {
  const StudentsScreen({super.key});
  @override
  State<StudentsScreen> createState() => _StudentsScreenState();
}

class _StudentsScreenState extends State<StudentsScreen> {
  String q = '';
  String? group;

  Future<void> _import(AppState app) async {
    final f = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: ['xlsx']);
    if (f == null || f.path == null) return;
    final list = parseStudents(await File(f.path!).readAsBytes());
    if (!mounted) return;
    if (list.isEmpty) {
      toast(context, 'لم أجد طلبة في الملف. الأعمدة: رقم التسجيل، اللقب، الاسم، الفوج.');
      return;
    }
    final mode = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('استيراد ${list.length} طالب'),
        content: const Text('إضافة إلى القائمة الحالية أم استبدالها؟ الاستبدال يحذف الحضور والنقاط الحالية.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('إلغاء')),
          TextButton(onPressed: () => Navigator.pop(c, 'add'), child: const Text('إضافة')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.bad),
            onPressed: () => Navigator.pop(c, 'replace'),
            child: const Text('استبدال'),
          ),
        ],
      ),
    );
    if (mode == null) return;
    await app.store.replaceStudents(list, replace: mode == 'replace');
    if (mounted) toast(context, 'تم استيراد ${list.length} طالب');
  }

  Future<void> _edit(BuildContext context, AppState app, Student? st) async {
    final reg = TextEditingController(text: st?.regNo ?? '');
    final last = TextEditingController(text: st?.lastName ?? '');
    final first = TextEditingController(text: st?.firstName ?? '');
    final grp = TextEditingController(text: st?.group ?? '');
    final email = TextEditingController(text: st?.email ?? '');
    final phone = TextEditingController(text: st?.phone ?? '');
    final formKey = GlobalKey<FormState>();
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      builder: (c) => Padding(
        padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(c).viewInsets.bottom),
        child: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(st == null ? 'إضافة طالب' : 'تعديل طالب',
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              TextFormField(
                controller: reg,
                decoration: const InputDecoration(labelText: 'رقم التسجيل'),
                validator: (v) => (v ?? '').trim().isEmpty ? 'مطلوب' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: last,
                decoration: const InputDecoration(labelText: 'اللقب'),
                validator: (v) => (v ?? '').trim().isEmpty ? 'مطلوب' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: first,
                decoration: const InputDecoration(labelText: 'الاسم'),
                validator: (v) => (v ?? '').trim().isEmpty ? 'مطلوب' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(controller: grp, decoration: const InputDecoration(labelText: 'الفوج')),
              const SizedBox(height: 10),
              TextFormField(
                  controller: email,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'البريد (اختياري)')),
              const SizedBox(height: 10),
              TextFormField(
                  controller: phone,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'الهاتف (اختياري)')),
              const SizedBox(height: 16),
              Row(children: [
                if (st != null)
                  TextButton(
                    style: TextButton.styleFrom(foregroundColor: AppColors.bad),
                    onPressed: () async {
                      if (!await confirmDialog(c, 'حذف ${st.fullName} مع حضوره ونقاطه؟', ok: 'حذف', danger: true)) return;
                      await app.store.deleteStudent(st.id);
                      if (c.mounted) Navigator.pop(c);
                    },
                    child: const Text('حذف'),
                  ),
                const Spacer(),
                TextButton(onPressed: () => Navigator.pop(c), child: const Text('إلغاء')),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: () async {
                    if (!formKey.currentState!.validate()) return;
                    await app.store.saveStudent(Student(
                      id: st?.id ?? '',
                      regNo: reg.text.trim(),
                      lastName: last.text.trim(),
                      firstName: first.text.trim(),
                      group: grp.text.trim(),
                      email: email.text.trim(),
                      phone: phone.text.trim(),
                    ));
                    if (c.mounted) Navigator.pop(c);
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
    final groups = app.students.map((e) => e.group).where((e) => e.isNotEmpty).toSet().toList()..sort();
    final list = app.students.where((s) {
      if (group != null && s.group != group) return false;
      if (q.isEmpty) return true;
      return s.fullName.contains(q) || s.regNo.contains(q);
    }).toList();
    return Scaffold(
      appBar: AppBar(
        title: const Text('الطلبة'),
        actions: [
          IconButton(
            tooltip: 'استيراد Excel',
            icon: const Icon(Icons.upload_file_outlined),
            onPressed: () => _import(app),
          ),
          IconButton(
            tooltip: 'تصدير Excel',
            icon: const Icon(Icons.download_outlined),
            onPressed: () => shareBytes(studentsXlsx(app.snap), 'students.xlsx'),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        onPressed: () => _edit(context, app, null),
        child: const Icon(Icons.add),
      ),
      body: app.loading
          ? const LoadingList()
          : Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
                child: TextField(
                  onChanged: (v) => setState(() => q = v.trim()),
                  decoration: const InputDecoration(
                    hintText: 'بحث بالاسم أو رقم التسجيل',
                    prefixIcon: Icon(Icons.search),
                  ),
                ),
              ),
              if (groups.isNotEmpty)
                SizedBox(
                  height: 44,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    children: [
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 8),
                        child: ChoiceChip(
                          label: const Text('الكل'),
                          selected: group == null,
                          onSelected: (_) => setState(() => group = null),
                        ),
                      ),
                      for (final g in groups)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(end: 8),
                          child: ChoiceChip(
                            label: Text(g),
                            selected: group == g,
                            onSelected: (_) => setState(() => group = group == g ? null : g),
                          ),
                        ),
                    ],
                  ),
                ),
              Expanded(
                child: app.students.isEmpty
                    ? EmptyState(
                        icon: Icons.groups_outlined,
                        text: 'لا يوجد طلبة بعد. أضف طالباً أو استورد ملف Excel.',
                        action: 'تحميل بيانات تجريبية',
                        onAction: app.loadSample,
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.only(bottom: 90),
                        itemCount: list.length,
                        separatorBuilder: (_, _) => const Divider(),
                        itemBuilder: (c, i) {
                          final s = list[i];
                          return ListTile(
                            title: Text(s.fullName, style: const TextStyle(fontWeight: FontWeight.w500)),
                            subtitle: Text(
                              [s.regNo, if (s.group.isNotEmpty) s.group].join(' · '),
                              style: numStyle(size: 13, color: AppColors.muted),
                            ),
                            trailing: const Icon(Icons.edit_outlined, size: 18, color: AppColors.muted),
                            onTap: () => _edit(context, app, s),
                          );
                        },
                      ),
              ),
            ]),
    );
  }
}
