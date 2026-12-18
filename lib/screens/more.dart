import 'dart:convert';

import 'package:flutter/services.dart';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../excel_io.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'research_mgmt.dart' show publishProfileToAll;
import '../assignments.dart';
import '../auth_service.dart' show loadPlatformLists;
import 'group_picker.dart';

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
            if (c.level.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2, bottom: 4),
                child: Text('سنة المقياس «${c.level}»: لا يرى المقياس إلا طالب سنته وتخصصه مطابقان لها.',
                    style: TextStyle(color: AppColors.muted, fontSize: 12.5)),
              ),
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
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Container(
                          width: 18,
                          height: 18,
                          margin: const EdgeInsets.only(top: 2, left: 8),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: AppColors.good.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Icon(Icons.check, size: 12, color: AppColors.good),
                        ),
                        Expanded(child: Text(o, style: const TextStyle(height: 1.45))),
                      ]),
                    ),
                ]),
        ),
        Panel(
          title: 'المحاور الدراسية',
          child: c.axes.isEmpty
              ? Text('لم تُضف محاور بعد', style: TextStyle(color: AppColors.muted))
              : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  for (var i = 0; i < c.axes.length; i++)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Container(
                          width: 18,
                          height: 18,
                          margin: const EdgeInsets.only(top: 2, left: 8),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.10),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text('${i + 1}',
                              style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: AppColors.primary)),
                        ),
                        Expanded(child: Text(c.axes[i], style: const TextStyle(height: 1.45))),
                      ]),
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
            // Free text, prefilled with what is stored, because the student's
            // own year has to match it letter for letter.
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              TextField(
                key: const ValueKey('level-field'),
                controller: c['level'],
                decoration: const InputDecoration(
                  labelText: 'المستوى (السنة)',
                  helperText: 'سنة الطالب في حسابه يجب أن تطابق هذا الحرف (مثال: ماستر 1).',
                ),
              ),
              Wrap(spacing: 8, children: [
                for (final y in kYears)
                  ActionChip(
                    label: Text(y),
                    onPressed: () => setState(() => c['level']!.text = y),
                  ),
              ]),
            ])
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
  AssignmentService? _svc;
  List<String> _myGroups = const [];
  CatalogLists _lists = const CatalogLists();

  @override
  void initState() {
    super.initState();
    _loadMine();
  }

  Future<void> _loadMine() async {
    // No Firebase (widget tests, screenshot renders) means no assignments to
    // read; the rest of the screen behaves exactly as before.
    if (Firebase.apps.isEmpty) return;
    final app = context.read<AppState>();
    final code = app.course.portalCode;
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    if (uid.isEmpty || code.isEmpty) return;
    try {
      _svc = AssignmentService();
      final g = await _svc!.myGroups(code, yearKeyOf(app.course.level), uid);
      List<String> opts = const [];
      try {
        opts = (await loadPlatformLists()).groups;
      } catch (_) {}
      if (mounted) {
        setState(() {
          _myGroups = g;
          _lists = CatalogLists(specialties: _lists.specialties, years: _lists.years, groups: opts);
        });
      }
    } catch (_) {
      if (mounted) setState(() => _svc = null);
    }
  }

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
          title: 'نشر المقياس',
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('حين تكتمل الشروط يظهر المقياس في تطبيق الطلبة من نفس التخصص والسنة، ويطلبون الانضمام إليه بأنفسهم، ثم تقبل طلباتهم من «طلبات الطلبة».',
                style: TextStyle(color: AppColors.muted)),
            const SizedBox(height: 10),
            if (_svc != null)
              GroupPicker(
              options: _lists.groups,
              initial: _myGroups,
              loadTaken: () => _svc!.takenGroups(code, yearKeyOf(app.course.level)),
              save: (g) async {
                final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
                final r = await _svc!.claimGroups(
                  moduleId: code,
                  moduleName: app.course.name,
                  specialty: app.course.specialty,
                  year: app.course.level,
                  portalCode: code,
                  teacherUid: uid,
                  groups: g,
                );
                if (mounted) setState(() => _myGroups = r.mine);
                return r;
              },
              onSaved: (g) => setState(() => _myGroups = g),
            ),
            if (_svc != null) const SizedBox(height: 14),
            _PublishChecklist(app: app),
            const SizedBox(height: 10),
            FilledButton(
              onPressed: busy
                  ? null
                  : () async {
                      if (_svc != null && _myGroups.isEmpty) {
                        final ok = await confirmPublishToEveryone(context);
                        if (!ok) return;
                      }
                      var n = 0;
                      await _run('تم نشر المقياس', () async {
                        n = await app.store.syncPortal(app.snap);
                      });
                      if (mounted && n > 0) toast(this.context, 'تم نشر $n طالب');
                    },
              child: const Text('نشر / تحديث المقياس'),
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
    final items = <(String, bool)>[
      ('اسم المقياس (القائمة > التعريف بالمقياس)', c.name.isNotEmpty && c.name != 'اسم المقياس'),
      ('التخصص (التعريف بالمقياس)', c.specialty.isNotEmpty),
      ('المستوى / السنة (التعريف بالمقياس)', c.level.isNotEmpty),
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
      const SizedBox(height: 6),
      const Text('لا رمز ولا تسجيل مسبق: الطالب من نفس التخصص والسنة يرى المقياس ويطلب الانضمام، وأنت تقبل.',
          style: TextStyle(fontSize: 12.5)),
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
