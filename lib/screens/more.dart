

import 'package:firebase_core/firebase_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../data/backend.dart';

import '../app_state.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import '../design_system.dart';
import 'research_mgmt.dart' show publishProfileToAll;
import '../assignments.dart';
import '../structure.dart';
import 'structure_picker.dart';
import '../auth_service.dart' show loadPlatformLists;
import 'group_picker.dart';
import 'change_password.dart';

typedef SignOut = Future<void> Function();

class CourseScreen extends StatelessWidget {
  const CourseScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final c = app.course;
    Widget row(String k, String v) => Container(
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: Ds.line, width: 1)),
          ),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(
              width: 108,
              child: Text(k, style: TextStyle(fontFamily: Ds.fontFamily, fontSize: 13, color: Ds.muted)),
            ),
            Expanded(
              child: Text(v.isEmpty ? '—' : v,
                  style: TextStyle(
                      fontFamily: Ds.fontFamily,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: Ds.ink,
                      height: 1.4)),
            ),
          ]),
        );

    Widget numbered(List<String> items, String empty, IconData icon) {
      if (items.isEmpty) {
        return Row(children: [
          Icon(icon, size: 18, color: Ds.muted),
          const SizedBox(width: 8),
          Text(empty, style: TextStyle(fontFamily: Ds.fontFamily, fontSize: 13, color: Ds.muted)),
        ]);
      }
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (var i = 0; i < items.length; i++)
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : 10),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                width: 22,
                height: 22,
                margin: const EdgeInsets.only(top: 1, left: 9),
                alignment: Alignment.center,
                decoration: BoxDecoration(color: Ds.pale, borderRadius: BorderRadius.circular(8)),
                child: Text('${i + 1}',
                    style: TextStyle(
                        fontFamily: Ds.fontFamily, fontSize: 11, fontWeight: FontWeight.w800, color: Ds.teal)),
              ),
              Expanded(
                child: Text(items[i],
                    style: TextStyle(
                        fontFamily: Ds.fontFamily, fontSize: 13.5, color: Ds.body, height: 1.5)),
              ),
            ]),
          ),
      ]);
    }

    return DsPage(
      title: 'التعريف بالمقياس',
      action: IconButton(
        icon: const Icon(Icons.edit_outlined),
        onPressed: () => pushApp(context, const CourseEditor()),
      ),
      child: Column(children: [
        DsCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            DsHead(
              icon: Icons.badge_outlined,
              title: 'البطاقة الفنية',
              subtitle: c.name.isEmpty ? 'لم يُضف اسم المقياس' : c.name,
            ),
            const SizedBox(height: 6),
            row('المستوى (السنة)', c.level),
            row('التخصص', c.specialty),
            FutureBuilder<UniStructure>(
              future: StructureSource.load(),
              builder: (ctx, snap) {
                final path = snap.data?.pathOf(c.specialtyId) ?? '';
                return row('الموقع في الجامعة', path.isEmpty ? (c.specialtyId.isEmpty ? 'غير مرتبط بالهيكل' : 'تخصص غير موجود في الهيكل') : path);
              },
            ),
            row('السداسي', c.semester),
            row('الوحدة', c.unit),
            row('الحجم الساعي', c.hours),
            row('المعامل', c.coef),
            row('الرصيد', c.credit),
            if (c.level.isNotEmpty) ...[
              const SizedBox(height: 12),
              DsInfoRow('سنة المقياس «${c.level}»: لا يرى المقياس إلا طالب سنته وتخصصه مطابقان لها.',
                  icon: Icons.visibility_outlined),
            ],
          ]),
        ),
        const SizedBox(height: 14),
        DsCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            DsHead(
              icon: Icons.flag_outlined,
              title: 'الأهداف',
              pill: c.objectives.isEmpty ? null : '${c.objectives.length}',
            ),
            const SizedBox(height: 14),
            numbered(c.objectives, 'لم تُضف أهداف بعد', Icons.flag_outlined),
          ]),
        ),
        const SizedBox(height: 14),
        DsCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            DsHead(
              icon: Icons.view_list_outlined,
              title: 'المحاور الدراسية',
              pill: c.axes.isEmpty ? null : '${c.axes.length}',
            ),
            const SizedBox(height: 14),
            numbered(c.axes, 'لم تُضف محاور بعد', Icons.view_list_outlined),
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
  String facultyId = '', departmentId = '', specialtyId = '';
  UniStructure structure = UniStructure.empty;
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
    facultyId = k.facultyId;
    departmentId = k.departmentId;
    specialtyId = k.specialtyId;
    StructureSource.load().then((s) {
      if (mounted) setState(() => structure = s);
    });
  }

  /// The tree, as one card: the current place of the module, and the way to
  /// move it. Picking a specialty also fills the free-text specialty and the
  /// year, so the old fields and the new path never disagree.
  Widget _structureCard() {
    final path = structure.pathOf(specialtyId);
    return DsCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const DsHead(icon: Icons.account_balance_outlined, title: 'موقع المقياس في الجامعة', subtitle: 'من هيكل الجامعة'),
        const SizedBox(height: 10),
        Text(
          path.isEmpty
              ? (specialtyId.isEmpty
                  ? 'غير مرتبط بالهيكل بعد. المقياس يعمل بالنصّ الحرّ أسفله، ويمكنك ربطه الآن.'
                  : 'التخصص المحفوظ لم يعد موجوداً في الهيكل. المقياس يعمل بالنصّ الحرّ أسفله.')
              : path,
          style: TextStyle(fontFamily: Ds.fontFamily, fontSize: 13, height: 1.6, color: path.isEmpty ? Ds.muted : Ds.ink, fontWeight: path.isEmpty ? FontWeight.w400 : FontWeight.w700),
        ),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            child: DsGhost(
              label: structure.isEmpty ? 'الهيكل غير متاح' : 'اختيار من الهيكل',
              onPressed: structure.isEmpty
                  ? null
                  : () async {
                      final picked = await pickStructureSpecialty(context, structure,
                          facultyId: facultyId, departmentId: departmentId);
                      if (picked == null) return;
                      setState(() {
                        facultyId = picked.facultyId;
                        departmentId = picked.departmentId;
                        specialtyId = picked.specialty.id;
                        c['specialty']!.text = picked.specialty.name;
                        if (picked.specialty.year.isNotEmpty) c['level']!.text = picked.specialty.year;
                      });
                    },
            ),
          ),
          if (specialtyId.isNotEmpty) ...[
            const SizedBox(width: 8),
            Expanded(
              child: DsGhost(
                label: 'إزالة الربط',
                onPressed: () => setState(() => specialtyId = ''),
              ),
            ),
          ],
        ]),
      ]),
    );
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
    Widget field(String key, String label, {int lines = 1, Key? vkey, String? helper}) => TextField(
          key: vkey,
          controller: key.isEmpty ? null : c[key],
          maxLines: lines,
          decoration: InputDecoration(labelText: label, helperText: helper),
        );

    return DsPage(
      title: 'تعديل المقياس',
      child: Column(children: [
        DsCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const DsHead(icon: Icons.person_outline, title: 'تعريف بالأستاذ', subtitle: 'يظهر للطلبة في التطبيق'),
            const SizedBox(height: 14),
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
        _structureCard(),
        const SizedBox(height: 14),
        DsCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const DsHead(icon: Icons.badge_outlined, title: 'البطاقة الفنية'),
            const SizedBox(height: 14),
            for (final e in labels.entries) ...[
              if (e.key == 'level')
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  TextField(
                    key: const ValueKey('level-field'),
                    controller: c['level'],
                    decoration: const InputDecoration(
                      labelText: 'المستوى (السنة)',
                      helperText: 'سنة الطالب في حسابه يجب أن تطابق هذا الحرف (مثال: ماستر 1).',
                      helperMaxLines: 2,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final y in kYears)
                      ActionChip(
                        label: Text(y,
                            style: TextStyle(
                                fontFamily: Ds.fontFamily,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: c['level']!.text == y ? Ds.teal : Ds.body)),
                        backgroundColor: c['level']!.text == y ? Ds.pale : Ds.card,
                        side: BorderSide(color: c['level']!.text == y ? Ds.pale : Ds.line),
                        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Ds.rPill)),
                        onPressed: () => setState(() => c['level']!.text = y),
                      ),
                  ]),
                ])
              else
                field(e.key, e.value),
              const SizedBox(height: 10),
            ],
          ]),
        ),
        const SizedBox(height: 14),
        DsCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const DsHead(icon: Icons.flag_outlined, title: 'الأهداف والمحاور'),
            const SizedBox(height: 14),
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
          ]),
        ),
        const SizedBox(height: 18),
        DsPrimary(
          key: const ValueKey('save-course'),
          label: 'حفظ',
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
              facultyId: specialtyId.isEmpty ? '' : facultyId,
              departmentId: specialtyId.isEmpty ? '' : departmentId,
              specialtyId: specialtyId,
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
        ),
        const SizedBox(height: 10),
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
    final uid = currentUid ?? '';
    if (uid.isEmpty || code.isEmpty) return;
    try {
      _svc = newAssignmentService();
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
        DsCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const DsHead(icon: Icons.public_outlined, title: 'نشر المقياس', subtitle: 'حتى يراه الطلبة في تطبيقهم'),
            const SizedBox(height: 12),
            Text('حين تكتمل الشروط يظهر المقياس في تطبيق الطلبة من نفس التخصص والسنة، ويطلبون الانضمام إليه بأنفسهم، ثم تقبل طلباتهم من «طلبات الطلبة».',
                style: TextStyle(fontFamily: Ds.fontFamily, fontSize: 13, height: 1.55, color: Ds.body)),
            const SizedBox(height: 10),
            if (_svc != null)
              GroupPicker(
              options: _lists.groups,
              initial: _myGroups,
              loadTaken: () => _svc!.takenGroups(code, yearKeyOf(app.course.level)),
              save: (g) async {
                final uid = currentUid ?? '';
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
            _StructureTile(app: app),
            const SizedBox(height: 14),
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
          ]),
        ),
        const AppPrefsPanels(),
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


/// Where the module sits in the university tree, right inside the publish card
/// so it is not hidden one screen deeper in the module editor.
class _StructureTile extends StatelessWidget {
  final AppState app;
  const _StructureTile({required this.app});
  @override
  Widget build(BuildContext context) {
    final c = app.course;
    return FutureBuilder<UniStructure>(
      future: StructureSource.load(),
      builder: (ctx, snap) {
        final s = snap.data ?? UniStructure.empty;
        final path = s.pathOf(c.specialtyId);
        final linked = path.isNotEmpty;
        return Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: Ds.pale,
            borderRadius: const BorderRadius.all(Ds.rCard),
            border: Border.all(color: Ds.line),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Icon(Icons.account_balance_outlined, size: 19, color: Ds.teal),
              const SizedBox(width: 8),
              Expanded(
                child: Text('موقع المقياس في الجامعة',
                    style: TextStyle(fontFamily: Ds.fontFamily, fontWeight: FontWeight.w800, fontSize: 13, color: Ds.ink)),
              ),
              if (linked) Icon(Icons.check_circle_rounded, size: 17, color: AppColors.good),
            ]),
            const SizedBox(height: 6),
            Text(
              linked ? path : (s.isEmpty ? 'الهيكل غير متاح الآن. افتح «التعريف بالمقياس» وأعد المحاولة.' : 'غير مرتبط بالهيكل. اختر الكلية والقسم والسنة والشعبة.'),
              style: TextStyle(fontFamily: Ds.fontFamily, fontSize: 12, height: 1.6, color: linked ? Ds.body : Ds.muted),
            ),
            const SizedBox(height: 10),
            if (s.isEmpty)
              Text('الهيكل غير متاح الآن. أعد المحاولة بعد قليل.',
                  style: TextStyle(fontFamily: Ds.fontFamily, fontSize: 12, color: Ds.muted))
            else
              StructureSelectors(
                structure: s,
                value: StructurePath(
                  facultyId: c.facultyId,
                  departmentId: c.departmentId,
                  year: c.level,
                  specialtyId: c.specialtyId,
                ),
                // The group belongs to the roster, not to the module's place
                // in the tree: no group picker on this screen.
                showGroup: false,
                onChanged: (v) async {
                  final spec = s.specialty(v.specialtyId);
                  final next = c.copyWith(
                    facultyId: v.facultyId,
                    departmentId: v.departmentId,
                    specialtyId: v.specialtyId,
                    specialty: spec?.name ?? '',
                    level: spec != null && spec.year.isNotEmpty ? spec.year : '',
                  );
                  await app.store.saveCourse(next);
                  if (context.mounted) toast(context, 'تم حفظ موقع المقياس');
                },
              ),
          ]),
        );
      },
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
        DsCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const DsHead(icon: Icons.contrast_outlined, title: 'المظهر'),
            const SizedBox(height: 6),
            ValueListenableBuilder<bool>(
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
          ]),
        ),
        DsCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const DsHead(
              icon: Icons.lock_outline,
              title: 'كلمة السر',
              subtitle: 'تغييرها من هنا، للطالب والأستاذ بنفس الطريقة.',
            ),
            const SizedBox(height: 10),
            DsGhost(
              label: 'تغيير كلمة السر',
              icon: Icons.lock_reset,
              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => ChangePasswordScreen(
                  change: (current, next) => newAuthService().changePassword(current: current, next: next),
                ),
              )),
            ),
          ]),
        ),
    ]);
  }
}

class StudentSettingsScreen extends StatelessWidget {
  final SignOut? onSignOut;
  const StudentSettingsScreen({super.key, this.onSignOut});
  @override
  Widget build(BuildContext context) {
    return DsPage(
      title: 'الإعدادات',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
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
