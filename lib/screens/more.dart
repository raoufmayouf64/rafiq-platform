import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../excel_io.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'research.dart';

typedef SignOut = Future<void> Function();

class MoreScreen extends StatelessWidget {
  final SignOut? onSignOut;
  final String? email;
  const MoreScreen({super.key, this.onSignOut, this.email});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('المزيد')),
      body: ListView(children: [
        ListTile(
          leading: const Icon(Icons.menu_book_outlined, color: AppColors.primary),
          title: const Text('التعريف بالمقياس'),
          trailing: const Icon(Icons.chevron_left),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CourseScreen())),
        ),
        const Divider(),
        ListTile(
          leading: const Icon(Icons.assignment_outlined, color: AppColors.primary),
          title: const Text('مواضيع البحوث'),
          trailing: const Icon(Icons.chevron_left),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ResearchScreen())),
        ),
        const Divider(),
        ListTile(
          leading: const Icon(Icons.settings_outlined, color: AppColors.primary),
          title: const Text('الإعدادات'),
          trailing: const Icon(Icons.chevron_left),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SettingsScreen(onSignOut: onSignOut))),
        ),
        const Divider(),
        if (email != null)
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(email!, style: numStyle(size: 13, color: AppColors.muted)),
          ),
      ]),
    );
  }
}

class CourseScreen extends StatelessWidget {
  const CourseScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final c = app.course;
    Widget row(String k, String v) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(children: [
            SizedBox(width: 110, child: Text(k, style: const TextStyle(color: AppColors.muted))),
            Expanded(child: Text(v.isEmpty ? '—' : v, style: numStyle(size: 14))),
          ]),
        );
    return Scaffold(
      appBar: AppBar(
        title: const Text('التعريف بالمقياس'),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CourseEditor())),
          ),
        ],
      ),
      body: ListView(padding: const EdgeInsets.all(14), children: [
        Panel(
          title: 'البطاقة الفنية',
          child: Column(children: [
            row('المقياس', c.name),
            row('المستوى (السنة)', c.level),
            row('التخصص', c.specialty),
            row('السداسي', c.semester),
            row('الوحدة', c.unit),
            row('الحجم الساعي', c.hours),
            row('المعامل', c.coef),
            row('الرصيد', c.credit),
          ]),
        ),
        Panel(
          title: 'الأهداف',
          child: c.objectives.isEmpty
              ? const Text('لم تُضف أهداف بعد', style: TextStyle(color: AppColors.muted))
              : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  for (final o in c.objectives)
                    Padding(padding: const EdgeInsets.symmetric(vertical: 3), child: Text('• $o')),
                ]),
        ),
        Panel(
          title: 'المحاور الدراسية',
          child: c.axes.isEmpty
              ? const Text('لم تُضف محاور بعد', style: TextStyle(color: AppColors.muted))
              : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  for (var i = 0; i < c.axes.length; i++)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Text('${i + 1}. ${c.axes[i]}'),
                    ),
                ]),
        ),
      ]),
    );
  }
}

class CourseEditor extends StatefulWidget {
  const CourseEditor({super.key});
  @override
  State<CourseEditor> createState() => _CourseEditorState();
}

class _CourseEditorState extends State<CourseEditor> {
  late final Map<String, TextEditingController> c;
  late final TextEditingController objectives;
  late final TextEditingController axes;

  @override
  void initState() {
    super.initState();
    final k = context.read<AppState>().course;
    c = {
      'name': TextEditingController(text: k.name == 'اسم المقياس' ? '' : k.name),
      'level': TextEditingController(text: k.level),
      'specialty': TextEditingController(text: k.specialty),
      'semester': TextEditingController(text: k.semester),
      'unit': TextEditingController(text: k.unit),
      'hours': TextEditingController(text: k.hours),
      'coef': TextEditingController(text: k.coef),
      'credit': TextEditingController(text: k.credit),
    };
    objectives = TextEditingController(text: k.objectives.join('\n'));
    axes = TextEditingController(text: k.axes.join('\n'));
  }

  List<String> _lines(String t) =>
      t.split('\n').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();

  @override
  Widget build(BuildContext context) {
    const labels = {
      'name': 'اسم المقياس',
      'level': 'المستوى (السنة)',
      'specialty': 'التخصص',
      'semester': 'السداسي',
      'unit': 'الوحدة',
      'hours': 'الحجم الساعي',
      'coef': 'المعامل',
      'credit': 'الرصيد',
    };
    return Scaffold(
      appBar: AppBar(title: const Text('تعديل المقياس')),
      body: ListView(padding: const EdgeInsets.all(14), children: [
        for (final e in labels.entries) ...[
          if (e.key == 'level')
            DropdownButtonFormField<String>(
              initialValue: kYears.contains(c['level']!.text) ? c['level']!.text : null,
              decoration: InputDecoration(labelText: e.value),
              items: [for (final y in kYears) DropdownMenuItem(value: y, child: Text(y))],
              onChanged: (v) => c['level']!.text = v ?? '',
            )
          else
            TextField(controller: c[e.key], decoration: InputDecoration(labelText: e.value)),
          const SizedBox(height: 10),
        ],
        TextField(
          controller: objectives,
          maxLines: 5,
          decoration: const InputDecoration(labelText: 'الأهداف (هدف في كل سطر)'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: axes,
          maxLines: 6,
          decoration: const InputDecoration(labelText: 'المحاور (محور في كل سطر)'),
        ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: () async {
            final app = context.read<AppState>();
            final name = c['name']!.text.trim();
            await app.store.saveCourse(app.course.copyWith(
              name: name.isEmpty ? 'اسم المقياس' : name,
              level: c['level']!.text.trim(),
              specialty: c['specialty']!.text.trim(),
              semester: c['semester']!.text.trim(),
              unit: c['unit']!.text.trim(),
              hours: c['hours']!.text.trim(),
              coef: c['coef']!.text.trim(),
              credit: c['credit']!.text.trim(),
              objectives: _lines(objectives.text),
              axes: _lines(axes.text),
            ));
            if (context.mounted) Navigator.pop(context);
          },
          child: const Text('حفظ'),
        ),
      ]),
    );
  }
}

class SettingsScreen extends StatefulWidget {
  final SignOut? onSignOut;
  const SettingsScreen({super.key, this.onSignOut});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool busy = false;

  Future<void> _run(String okMsg, Future<void> Function() f) async {
    setState(() => busy = true);
    try {
      await f();
      if (mounted) toast(context, okMsg);
    } catch (e) {
      if (mounted) toast(context, 'تعذر التنفيذ: $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final code = app.course.portalCode;
    return Scaffold(
      appBar: AppBar(title: const Text('الإعدادات')),
      body: ListView(padding: const EdgeInsets.all(14), children: [
        Panel(
          title: 'بوابة الطالب',
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('يدخل الطالب برمز المقياس ورقم تسجيله فيرى حضوره ونقاطه فقط.',
                style: TextStyle(color: AppColors.muted)),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  decoration: BoxDecoration(
                    color: AppColors.bg,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Text(code.isEmpty ? 'لم يُنشأ رمز بعد' : code,
                      style: numStyle(size: 18, weight: FontWeight.w700)),
                ),
              ),
              if (code.isNotEmpty)
                IconButton(
                  tooltip: 'نسخ',
                  icon: const Icon(Icons.copy),
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: code));
                    if (context.mounted) toast(context, 'تم نسخ الرمز');
                  },
                ),
            ]),
            const SizedBox(height: 10),
            FilledButton(
              onPressed: busy
                  ? null
                  : () async {
                      if (code.isNotEmpty &&
                          !await confirmDialog(context, 'رمز جديد يلغي الرمز الحالي ويحذف سجلات الطلبة المنشورة به. متابعة؟',
                              ok: 'رمز جديد', danger: true)) {
                        return;
                      }
                      await _run('تم إنشاء الرمز. اضغط «تحديث بوابة الطلبة» لنشر النتائج.',
                          () async {
                        await app.store.regeneratePortalCode(app.snap);
                      });
                    },
              child: Text(code.isEmpty ? 'إنشاء رمز البوابة' : 'رمز جديد'),
            ),
            if (code.isNotEmpty) ...[
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: busy
                    ? null
                    : () async {
                    var n = 0;
                    await _run('تم تحديث البوابة', () async {
                      n = await app.store.syncPortal(app.snap);
                    });
                    if (mounted && n > 0) toast(this.context, 'تم نشر $n طالب');
                  },
                child: const Text('تحديث بوابة الطلبة'),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: busy
                    ? null
                    : () async {
                        final c = TextEditingController();
                        final reg = await showDialog<String>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: const Text('إعادة تعيين ربط طالب'),
                            content: Column(mainAxisSize: MainAxisSize.min, children: [
                              const Text('يفك ارتباط رقم التسجيل بحسابه الحالي ليتمكن الطالب الحقيقي من ربطه من جديد.'),
                              const SizedBox(height: 10),
                              TextField(
                                controller: c,
                                textDirection: TextDirection.ltr,
                                decoration: const InputDecoration(labelText: 'رقم التسجيل'),
                              ),
                            ]),
                            actions: [
                              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
                              FilledButton(onPressed: () => Navigator.pop(ctx, c.text), child: const Text('إعادة تعيين')),
                            ],
                          ),
                        );
                        if (reg == null || reg.trim().isEmpty) return;
                        await _run('تمت إعادة تعيين الربط', () => app.store.resetClaim(code, reg));
                      },
                child: const Text('إعادة تعيين ربط طالب'),
              ),
            ],
          ]),
        ),
        Panel(
          title: 'البيانات',
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            OutlinedButton.icon(
              icon: const Icon(Icons.data_object),
              label: const Text('نسخة احتياطية JSON'),
              onPressed: () => _run('تم التصدير', () async {
                final bytes = Uint8List.fromList(utf8.encode(
                    const JsonEncoder.withIndent('  ').convert(app.snap.toJson())));
                await shareBytes(bytes, 'rafiq-backup.json');
              }),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(foregroundColor: AppColors.bad),
              icon: const Icon(Icons.delete_sweep_outlined),
              label: const Text('مسح الحصص والنقاط'),
              onPressed: busy
                  ? null
                  : () async {
                      if (!await confirmDialog(context, 'حذف كل الحصص وسجلات الحضور والنقاط؟ لا يمكن التراجع. الطلبة يبقون.',
                          ok: 'مسح', danger: true)) {
                        return;
                      }
                      await _run('تم المسح', app.store.clearRecords);
                    },
            ),
          ]),
        ),
        if (widget.onSignOut != null)
          OutlinedButton.icon(
            icon: const Icon(Icons.logout),
            label: const Text('تسجيل الخروج'),
            onPressed: widget.onSignOut,
          ),
      ]),
    );
  }
}
