import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../excel_io.dart';
import '../models.dart';
import '../theme.dart';
import '../update_check.dart';
import '../widgets.dart';
import 'research_mgmt.dart' show publishProfileToAll;

typedef SignOut = Future<void> Function();

class CourseScreen extends StatelessWidget {
  const CourseScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final c = app.course;
    Widget row(String k, String v) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(children: [
            SizedBox(width: 110, child: Text(k, style: TextStyle(color: AppColors.muted))),
            Expanded(child: Text(v.isEmpty ? '—' : v, style: numStyle(size: 14))),
          ]),
        );
    return Scaffold(
      appBar: AppBar(
        title: const Text('التعريف بالمقياس'),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => pushApp(context, const CourseEditor()),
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
              ? Text('لم تُضف أهداف بعد', style: TextStyle(color: AppColors.muted))
              : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  for (final o in c.objectives)
                    Padding(padding: const EdgeInsets.symmetric(vertical: 3), child: Text('• $o')),
                ]),
        ),
        Panel(
          title: 'المحاور الدراسية',
          child: c.axes.isEmpty
              ? Text('لم تُضف محاور بعد', style: TextStyle(color: AppColors.muted))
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
  late final TextEditingController profName;
  late final TextEditingController profBio;
  late final TextEditingController profTitle;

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
    profName = TextEditingController(text: k.profName);
    profBio = TextEditingController(text: k.profBio);
    profTitle = TextEditingController(text: k.profTitle);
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
        Panel(
          title: 'تعريف بالأستاذ',
          child: Column(children: [
            TextField(
              key: const ValueKey('prof-name'),
              controller: profName,
              decoration: const InputDecoration(labelText: 'اسم الأستاذ (يظهر للطلبة)'),
            ),
            const SizedBox(height: 10),
            TextField(
              key: const ValueKey('prof-title'),
              controller: profTitle,
              decoration: const InputDecoration(labelText: 'اللقب العلمي / الرتبة (اختياري، مثل: أستاذ محاضر)'),
            ),
            const SizedBox(height: 10),
            TextField(
              key: const ValueKey('prof-bio'),
              controller: profBio,
              maxLines: 5,
              decoration: const InputDecoration(labelText: 'نبذة عن الأستاذ (تظهر للطلبة)'),
            ),
          ]),
        ),
        const SizedBox(height: 14),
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
            final prev = app.course;
            final next = app.course.copyWith(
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
              profName: profName.text.trim(),
              profBio: profBio.text.trim(),
              profTitle: profTitle.text.trim(),
            );
            await app.store.saveCourse(next);
            final profChanged = prev.profName != next.profName || prev.profBio != next.profBio || prev.profTitle != next.profTitle;
            final hasProf = next.profName.isNotEmpty || next.profBio.isNotEmpty || next.profTitle.isNotEmpty;
            if (next.portalCode.isNotEmpty && (profChanged || hasProf)) {
              final why = await publishProfileToAll(app, next);
              if (context.mounted) {
                toast(context, why == null ? 'وصل التعريف بالأستاذ إلى الطلبة' : 'لم يصل التعريف: $why. اضغط حفظ للمحاولة مجددا');
              }
              if (why != null) return;
            }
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
            Text('يدخل الطالب برمز المقياس ورقم تسجيله فيرى حضوره ونقاطه فقط.',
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
            _PublishChecklist(app: app),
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
            const SizedBox(height: 8),
            OutlinedButton(
                onPressed: (busy || code.isEmpty)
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
          ]),
        ),
        const AppPrefsPanels(),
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


/// Shows a teacher what is still missing before students can see the module
/// on the sign-up screen.
class _PublishChecklist extends StatelessWidget {
  final AppState app;
  const _PublishChecklist({required this.app});
  @override
  Widget build(BuildContext context) {
    final c = app.course;
    final groups = app.snap.students.where((s) => s.group.trim().isNotEmpty).length;
    final items = <(String, bool)>[
      ('اسم المقياس (القائمة > التعريف بالمقياس)', c.name.isNotEmpty && c.name != 'اسم المقياس'),
      ('التخصص (التعريف بالمقياس)', c.specialty.isNotEmpty),
      ('المستوى / السنة (التعريف بالمقياس)', c.level.isNotEmpty),
      ('طلبة لهم فوج (القائمة > الطلبة)', groups > 0),
      ('رمز البوابة (الزر أدناه)', c.portalCode.isNotEmpty),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('شروط ظهور المقياس للطلبة:', style: TextStyle(fontWeight: FontWeight.w700)),
      const SizedBox(height: 6),
      for (final i in items)
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Row(children: [
            Icon(i.$2 ? Icons.check_circle : Icons.radio_button_unchecked, size: 18, color: i.$2 ? AppColors.good : AppColors.bad),
            const SizedBox(width: 8),
            Expanded(child: Text(i.$1)),
          ]),
        ),
    ]);
  }
}


/// Background colour, update check and "who is Alrafiq": shared by the
/// teacher's and the student's settings.
class AppPrefsPanels extends StatelessWidget {
  const AppPrefsPanels({super.key});
  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Panel(
          title: 'المظهر',
          child: ValueListenableBuilder<bool>(
            valueListenable: darkMode,
            builder: (context, dark, _) => Material(
              color: Colors.transparent,
              child: SwitchListTile(
              key: const ValueKey('dark-switch'),
              contentPadding: EdgeInsets.zero,
              secondary: Icon(dark ? Icons.dark_mode_outlined : Icons.light_mode_outlined, color: AppColors.primary),
              title: const Text('الوضع الليلي'),
              subtitle: const Text('خلفية داكنة مريحة للعين في الليل'),
              value: dark,
              onChanged: setDarkMode,
            )),
          ),
        ),
        Panel(
          title: 'لون الخلفية',
          child: ValueListenableBuilder<Color>(
            valueListenable: bgColor,
            builder: (context, cur, _) => Wrap(spacing: 10, runSpacing: 10, children: [
              for (final o in kBgChoices)
                InkWell(
                  key: ValueKey('bg-${o.$2.toARGB32().toRadixString(16)}'),
                  onTap: () => setBgColor(o.$2),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    width: 92,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      color: o.$2,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                          color: cur.toARGB32() == o.$2.toARGB32() ? AppColors.primary : AppColors.border,
                          width: cur.toARGB32() == o.$2.toARGB32() ? 2 : 1),
                    ),
                    child: Column(children: [
                      Icon(cur.toARGB32() == o.$2.toARGB32() ? Icons.check_circle : Icons.circle_outlined,
                          size: 18, color: AppColors.primary),
                      const SizedBox(height: 4),
                      Text(o.$1, style: const TextStyle(fontSize: 12)),
                    ]),
                  ),
                ),
            ]),
          ),
        ),
        Panel(
          title: 'التحديثات',
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('الإصدار الحالي $kVersionName (رقم $kBuildNumber)', style: TextStyle(color: AppColors.muted)),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: const ValueKey('check-update'),
              icon: const Icon(Icons.system_update_alt),
              label: const Text('التحقق من وجود تحديث'),
              onPressed: () async {
                final r = await checkUpdate();
                if (!context.mounted) return;
                if (r.state == UpdateState.failed) {
                  toast(context, 'تعذر التحقق من التحديثات. تأكد من الاتصال وأعد المحاولة.');
                } else if (r.state == UpdateState.upToDate) {
                  toast(context, 'أنت تستعمل آخر إصدار');
                } else {
                  await showUpdateDialog(context, r.info!);
                }
              },
            ),
          ]),
        ),
        const Panel(
          title: 'من هو الرفيق',
          child: Text(
            'الرفيق منصة تساعد الأستاذ على تسيير مقياسه في مكان واحد: قائمة الطلبة والأفواج، الحضور، '
            'النقاط، البحوث وتقييمها بالمعايير، والإعلانات. ويدخل الطالب برمز المقياس ورقم تسجيله '
            'ليرى حضوره ونقاطه وبحثه فقط.',
            style: TextStyle(height: 1.6),
          ),
        ),
    ]);
  }
}

class StudentSettingsScreen extends StatelessWidget {
  final SignOut? onSignOut;
  const StudentSettingsScreen({super.key, this.onSignOut});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('الإعدادات')),
      body: ListView(padding: const EdgeInsets.all(14), children: [
        const AppPrefsPanels(),
        if (onSignOut != null)
          OutlinedButton.icon(
            icon: const Icon(Icons.logout),
            label: const Text('تسجيل الخروج'),
            onPressed: () async {
              Navigator.of(context).popUntil((r) => r.isFirst);
              await onSignOut!();
            },
          ),
      ]),
    );
  }
}
