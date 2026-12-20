import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../design_system.dart';
import '../models.dart';
import '../structure.dart';
import '../theme.dart';
import '../widgets.dart';

/// The university tree, edited from the phone: كلية/معهد ← قسم ← سنة ← شعبة.
///
/// Only the manager opens it. Everything it writes goes to one document, and
/// the app reads that document: nothing here is compiled into the build, so a
/// new faculty or a renamed branch needs no release.
class StructureAdminScreen extends StatefulWidget {
  /// Replaceable in tests. In the app the tree comes from Firestore.
  final Future<UniStructure> Function()? loader;
  final Future<void> Function(UniStructure)? saver;
  const StructureAdminScreen({super.key, this.loader, this.saver});
  @override
  State<StructureAdminScreen> createState() => _StructureAdminScreenState();
}

class _StructureAdminScreenState extends State<StructureAdminScreen> {
  UniStructure? _s;
  String? _error;
  bool _busy = false;
  final Set<String> _open = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final s = await (widget.loader?.call() ?? StructureSource.load(force: true));
      if (mounted) setState(() => _s = s);
    } catch (e) {
      if (mounted) setState(() => _error = 'تعذر تحميل الهيكل. تحقق من الاتصال ثم أعد المحاولة.');
    }
  }

  Future<void> _save(UniStructure next) async {
    setState(() => _busy = true);
    try {
      final save = widget.saver;
      if (save != null) {
        await save(next);
      } else {
        await StructureSource.save(next, by: FirebaseAuth.instance.currentUser?.uid ?? '');
      }
      if (mounted) setState(() => _s = next);
    } catch (_) {
      if (mounted) toast(context, 'تعذر الحفظ. تحقق من الاتصال ثم أعد المحاولة.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<String?> _ask(String title, {String initial = '', String? helper}) {
    final c = TextEditingController(text: initial);
    return showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: c,
          autofocus: true,
          decoration: InputDecoration(labelText: 'الاسم', helperText: helper, helperMaxLines: 2),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () {
              final v = c.text.trim();
              if (v.isEmpty) return;
              Navigator.pop(d, v);
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
  }

  // ---- tree edits -------------------------------------------------------

  UniStructure _withFaculties(List<FacNode> list) => UniStructure(university: _s!.university, faculties: list);

  List<FacNode> get _fac => [...(_s?.faculties ?? const <FacNode>[])];

  Future<void> _addFaculty() async {
    final name = await _ask('كلية أو معهد جديد');
    if (name == null || !mounted) return;
    final type = await showDialog<String>(
      context: context,
      builder: (d) => SimpleDialog(
        title: const Text('النوع'),
        children: [
          SimpleDialogOption(onPressed: () => Navigator.pop(d, 'كلية'), child: const Text('كلية')),
          SimpleDialogOption(onPressed: () => Navigator.pop(d, 'معهد'), child: const Text('معهد')),
        ],
      ),
    );
    final list = _fac;
    list.add(FacNode(
      id: 'fac-${DateTime.now().millisecondsSinceEpoch}',
      name: name,
      type: type ?? 'كلية',
      order: list.length + 1,
    ));
    await _save(_withFaculties(list));
  }

  Future<void> _renameFaculty(FacNode f) async {
    final name = await _ask('اسم الكلية أو المعهد', initial: f.name);
    if (name == null) return;
    await _save(_withFaculties([for (final x in _fac) x.id == f.id ? x.copyWith(name: name) : x]));
  }

  Future<void> _deleteFaculty(FacNode f) async {
    final ok = await confirmDialog(context, 'حذف «${f.name}» وكل أقسامه وتخصصاته؟', ok: 'حذف', danger: true);
    if (!ok) return;
    await _save(_withFaculties([for (final x in _fac) if (x.id != f.id) x]));
  }

  Future<void> _addDepartment(FacNode f) async {
    final name = await _ask('قسم جديد داخل ${f.name}');
    if (name == null) return;
    final deps = [...f.departments];
    deps.add(DepNode(id: 'dep-${DateTime.now().millisecondsSinceEpoch}', name: name, order: deps.length + 1));
    await _save(_withFaculties([for (final x in _fac) x.id == f.id ? x.copyWith(departments: deps) : x]));
  }

  Future<void> _renameDepartment(FacNode f, DepNode d) async {
    final name = await _ask('اسم القسم', initial: d.name);
    if (name == null) return;
    await _save(_withFaculties([
      for (final x in _fac)
        x.id == f.id
            ? x.copyWith(departments: [for (final y in x.departments) y.id == d.id ? y.copyWith(name: name) : y])
            : x
    ]));
  }

  Future<void> _deleteDepartment(FacNode f, DepNode d) async {
    final ok = await confirmDialog(context, 'حذف «${d.name}» وكل تخصصاته؟', ok: 'حذف', danger: true);
    if (!ok) return;
    await _save(_withFaculties([
      for (final x in _fac)
        x.id == f.id ? x.copyWith(departments: [for (final y in x.departments) if (y.id != d.id) y]) : x
    ]));
  }

  Future<void> _addSpecialty(FacNode f, DepNode d) async {
    final name = await _ask('شعبة أو تخصص جديد داخل ${d.name}');
    if (name == null || !mounted) return;
    final year = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('السنة'),
        children: [
          SimpleDialogOption(onPressed: () => Navigator.pop(ctx, ''), child: const Text('بلا سنة (تُحدَّد لاحقاً)')),
          for (final y in kYears)
            SimpleDialogOption(onPressed: () => Navigator.pop(ctx, y), child: Text(y)),
        ],
      ),
    );
    // The year is written only when he picks one. An empty year is a real
    // answer here: the tree shows the branch under «بلا سنة» until he sets it,
    // and nothing is guessed from a degree label.
    final cycle = (year ?? '').startsWith('ماستر') ? 'ماستر' : 'ليسانس';
    final specs = [...d.specialties];
    specs.add(SpecNode(
      id: 'sp-${DateTime.now().millisecondsSinceEpoch}',
      name: name,
      year: year ?? '',
      cycle: cycle,
      order: specs.length + 1,
    ));
    await _save(_withFaculties([
      for (final x in _fac)
        x.id == f.id
            ? x.copyWith(departments: [for (final y in x.departments) y.id == d.id ? y.copyWith(specialties: specs) : y])
            : x
    ]));
  }

  Future<void> _renameSpecialty(FacNode f, DepNode d, SpecNode s) async {
    final name = await _ask('اسم الشعبة', initial: s.name);
    if (name == null) return;
    await _save(_withFaculties([
      for (final x in _fac)
        x.id == f.id
            ? x.copyWith(departments: [
                for (final y in x.departments)
                  y.id == d.id
                      ? y.copyWith(specialties: [for (final z in y.specialties) z.id == s.id ? z.copyWith(name: name) : z])
                      : y
              ])
            : x
    ]));
  }

  Future<void> _editYear(FacNode f, DepNode d, SpecNode s) async {
    final year = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text('سنة «${s.name}»'),
        children: [
          SimpleDialogOption(onPressed: () => Navigator.pop(ctx, ''), child: const Text('بلا سنة')),
          for (final y in kYears)
            SimpleDialogOption(onPressed: () => Navigator.pop(ctx, y), child: Text(y)),
        ],
      ),
    );
    if (year == null || !mounted) return;
    final cycle = year.startsWith('ماستر') ? 'ماستر' : (year.isEmpty ? s.cycle : 'ليسانس');
    await _save(_withFaculties([
      for (final x in _fac)
        x.id == f.id
            ? x.copyWith(departments: [
                for (final y in x.departments)
                  y.id == d.id
                      ? y.copyWith(specialties: [
                          for (final z in y.specialties)
                            z.id == s.id ? z.copyWith(year: year, cycle: cycle) : z
                        ])
                      : y
              ])
            : x
    ]));
  }

  Future<void> _deleteSpecialty(FacNode f, DepNode d, SpecNode s) async {
    final ok = await confirmDialog(context, 'حذف «${s.name}» من ${d.name}؟', ok: 'حذف', danger: true);
    if (!ok) return;
    await _save(_withFaculties([
      for (final x in _fac)
        x.id == f.id
            ? x.copyWith(departments: [
                for (final y in x.departments)
                  y.id == d.id ? y.copyWith(specialties: [for (final z in y.specialties) if (z.id != s.id) z]) : y
              ])
            : x
    ]));
  }

  // ---- view -------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final s = _s;
    return DsPage(
      title: 'لوحة التحكم',
      action: IconButton(
        icon: const Icon(Icons.refresh),
        tooltip: 'تحديث',
        onPressed: _busy ? null : _load,
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        DsCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const DsHead(icon: Icons.account_balance_outlined, title: 'الجامعة', subtitle: 'كلية/معهد ← قسم ← سنة ← شعبة'),
            const SizedBox(height: 10),
            Text(
              'هذه اللوحة هي ما تختار منه الجذوع والأقسام والشعب عند تسجيل الطالب ونشر المقياس. الفوج ليس مستوى في الهيكل: لكل شعبة أفواجها، والطالب يختار فوجه منها عند التسجيل.',
              style: TextStyle(fontFamily: Ds.fontFamily, fontSize: 12.5, height: 1.6, color: Ds.muted),
            ),
            const SizedBox(height: 12),
            DsPrimary(
              label: 'إضافة كلية أو معهد',
              onPressed: _busy ? null : _addFaculty,
            ),
          ]),
        ),
        const SizedBox(height: 14),
        if (_error != null)
          DsCard(child: Text(_error!, style: TextStyle(fontFamily: Ds.fontFamily, color: AppColors.bad)))
        else if (s == null)
          const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))
        else if (s.isEmpty)
          DsCard(child: Text('لا يوجد شيء بعد. ابدأ بإضافة كلية.', style: TextStyle(fontFamily: Ds.fontFamily, color: Ds.muted)))
        else
          for (final f in s.faculties) _facultyCard(f),
      ]),
    );
  }

  Widget _facultyCard(FacNode f) {
    final open = _open.contains(f.id);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(color: Ds.card, borderRadius: const BorderRadius.all(Ds.rCard), boxShadow: Ds.cardShadow),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        InkWell(
          borderRadius: const BorderRadius.all(Ds.rCard),
          onTap: () => setState(() => open ? _open.remove(f.id) : _open.add(f.id)),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
            child: Row(children: [
              Icon(open ? Icons.expand_less : Icons.expand_more, color: Ds.muted),
              const SizedBox(width: 8),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(f.name, style: TextStyle(fontFamily: Ds.fontFamily, fontWeight: FontWeight.w800, fontSize: 14, color: Ds.ink)),
                  const SizedBox(height: 2),
                  Text('${f.type} · ${f.branches.length} جذع · ${f.departments.length} قسم',
                      style: TextStyle(fontFamily: Ds.fontFamily, fontSize: 11.5, color: Ds.muted)),
                ]),
              ),
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert, size: 20),
                onSelected: (v) {
                  if (v == 'rename') _renameFaculty(f);
                  if (v == 'delete') _deleteFaculty(f);
                  if (v == 'add-dep') _addDepartment(f);
                  if (v == 'add-branch') _addBranch(f);
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'add-branch', child: Text('إضافة جذع مشترك')),
                  PopupMenuItem(value: 'add-dep', child: Text('إضافة قسم')),
                  PopupMenuItem(value: 'rename', child: Text('تغيير الاسم')),
                  PopupMenuItem(value: 'delete', child: Text('حذف')),
                ],
              ),
            ]),
          ),
        ),
        if (open)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final b in f.branches) _branchBlock(f, b),
              for (final d in f.departments) _departmentBlock(f, d),
              if (f.departments.isEmpty && f.branches.isEmpty)
                Text('لا أقسام بعد.', style: TextStyle(fontFamily: Ds.fontFamily, fontSize: 12.5, color: Ds.muted)),
            ]),
          ),
      ]),
    );
  }

  /// A common core sits directly under the faculty, at the same level as a
  /// department, and carries its own year. It is not a department.
  Widget _branchBlock(FacNode f, SpecNode b) {
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(
        color: Ds.pale.withValues(alpha: 0.35),
        borderRadius: const BorderRadius.all(Ds.rCard),
        border: Border.all(color: Ds.teal.withValues(alpha: 0.25)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.call_split, size: 16, color: Ds.teal),
          const SizedBox(width: 6),
          Expanded(
            child: Text(b.name,
                style: TextStyle(fontFamily: Ds.fontFamily, fontWeight: FontWeight.w800, fontSize: 13.5, color: Ds.ink)),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_horiz, size: 18),
            onSelected: (v) {
              if (v == 'year') _editBranchYear(f, b);
              if (v == 'rename') _renameBranch(f, b);
              if (v == 'delete') _deleteBranch(f, b);
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'year', child: Text('السنة')),
              PopupMenuItem(value: 'rename', child: Text('تغيير الاسم')),
              PopupMenuItem(value: 'delete', child: Text('حذف')),
            ],
          ),
        ]),
        const SizedBox(height: 4),
        Row(children: [
          const SizedBox(width: 8),
          Text(b.year.isEmpty ? 'بلا سنة' : b.year,
              style: TextStyle(fontFamily: Ds.fontFamily, fontSize: 12, fontWeight: FontWeight.w700, color: Ds.teal)),
          const Spacer(),
          InkWell(
            onTap: () => _editBranchYear(f, b),
            child: Padding(padding: const EdgeInsets.all(6), child: Icon(Icons.event_outlined, size: 16, color: Ds.muted)),
          ),
        ]),
        _groupsBlock(f, b),
      ]),
    );
  }

  /// The أفواج of one branch: chips you add, rename and remove. They belong to
  /// the branch, not to a level of the tree.
  Widget _groupsBlock(FacNode f, SpecNode s) {
    return Padding(
      padding: const EdgeInsets.only(top: 8, right: 8, left: 8),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text('الأفواج',
              style: TextStyle(fontFamily: Ds.fontFamily, fontSize: 11.5, fontWeight: FontWeight.w700, color: Ds.muted)),
          for (final g in s.groups)
            InkWell(
              borderRadius: const BorderRadius.all(Ds.rCard),
              onTap: () => _groupMenu(f, s, g),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: Ds.card,
                  borderRadius: const BorderRadius.all(Ds.rCard),
                  border: Border.all(color: Ds.line),
                ),
                child: Text(g, style: TextStyle(fontFamily: Ds.fontFamily, fontSize: 11.5, fontWeight: FontWeight.w700, color: Ds.ink)),
              ),
            ),
          InkWell(
            borderRadius: const BorderRadius.all(Ds.rCard),
            onTap: () => _addGroup(f, s),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: Ds.pale,
                borderRadius: const BorderRadius.all(Ds.rCard),
                border: Border.all(color: Ds.teal.withValues(alpha: 0.4)),
              ),
              child: Text('+ فوج',
                  style: TextStyle(fontFamily: Ds.fontFamily, fontSize: 11.5, fontWeight: FontWeight.w800, color: Ds.teal)),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _addGroup(FacNode f, SpecNode s) async {
    final name = await _ask('اسم الفوج', initial: 'فوج ${s.groups.length + 1}');
    if (name == null || name.trim().isEmpty) return;
    await _saveNode(f, s.copyWith(groups: [...s.groups, name.trim()]));
  }

  Future<void> _groupMenu(FacNode f, SpecNode s, String g) async {
    final action = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(g),
        children: [
          SimpleDialogOption(onPressed: () => Navigator.pop(ctx, 'rename'), child: const Text('تغيير الاسم')),
          SimpleDialogOption(onPressed: () => Navigator.pop(ctx, 'delete'), child: const Text('حذف')),
        ],
      ),
    );
    if (action == null || !mounted) return;
    if (action == 'rename') {
      final name = await _ask('اسم الفوج', initial: g);
      if (name == null || name.trim().isEmpty) return;
      await _saveNode(f, s.copyWith(groups: [for (final x in s.groups) x == g ? name.trim() : x]));
    } else if (action == 'delete') {
      await _saveNode(f, s.copyWith(groups: [for (final x in s.groups) if (x != g) x]));
    }
  }

  /// Saves one node wherever it lives: a faculty branch or a department's.
  Future<void> _saveNode(FacNode f, SpecNode s) async {
    await _save(_withFaculties([
      for (final x in _fac)
        x.id != f.id
            ? x
            : x.copyWith(
                branches: [for (final b in x.branches) b.id == s.id ? s : b],
                departments: [
                  for (final d in x.departments)
                    d.copyWith(specialties: [for (final z in d.specialties) z.id == s.id ? s : z])
                ],
              )
    ]));
  }

  Future<void> _addBranch(FacNode f) async {
    final name = await _ask('اسم الجذع المشترك');
    if (name == null) return;
    final branches = [
      ...f.branches,
      SpecNode(
          id: 'sp-${DateTime.now().millisecondsSinceEpoch}',
          name: name,
          year: 'ليسانس 1',
          cycle: 'ليسانس',
          order: f.branches.length + 1)
    ];
    await _save(_withFaculties([for (final x in _fac) x.id == f.id ? x.copyWith(branches: branches) : x]));
  }

  Future<void> _renameBranch(FacNode f, SpecNode b) async {
    final name = await _ask('اسم الجذع المشترك', initial: b.name);
    if (name == null) return;
    await _save(_withFaculties([
      for (final x in _fac)
        x.id == f.id ? x.copyWith(branches: [for (final y in x.branches) y.id == b.id ? y.copyWith(name: name) : y]) : x
    ]));
  }

  Future<void> _deleteBranch(FacNode f, SpecNode b) async {
    await _save(_withFaculties([
      for (final x in _fac)
        x.id == f.id ? x.copyWith(branches: [for (final y in x.branches) if (y.id != b.id) y]) : x
    ]));
  }

  Future<void> _editBranchYear(FacNode f, SpecNode b) async {
    final year = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text('سنة «${b.name}»'),
        children: [
          SimpleDialogOption(onPressed: () => Navigator.pop(ctx, ''), child: const Text('بلا سنة')),
          for (final y in kYears) SimpleDialogOption(onPressed: () => Navigator.pop(ctx, y), child: Text(y)),
        ],
      ),
    );
    if (year == null || !mounted) return;
    final cycle = year.startsWith('ماستر') ? 'ماستر' : 'ليسانس';
    await _save(_withFaculties([
      for (final x in _fac)
        x.id == f.id
            ? x.copyWith(branches: [for (final y in x.branches) y.id == b.id ? y.copyWith(year: year, cycle: cycle) : y])
            : x
    ]));
  }

  Widget _departmentBlock(FacNode f, DepNode d) {
    final byYear = <String, List<SpecNode>>{};
    for (final s in d.specialties) {
      (byYear[s.year.isEmpty ? 'بلا سنة' : s.year] ??= []).add(s);
    }
    final years = byYear.keys.toList()..sort((a, b) {
        final ia = kYears.indexOf(a), ib = kYears.indexOf(b);
        if (ia >= 0 && ib >= 0) return ia.compareTo(ib);
        if (ia >= 0) return -1;
        if (ib >= 0) return 1;
        return a.compareTo(b);
      });
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(color: Ds.pale.withValues(alpha: 0.35), borderRadius: const BorderRadius.all(Ds.rCard)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: Text(d.name,
                style: TextStyle(fontFamily: Ds.fontFamily, fontWeight: FontWeight.w800, fontSize: 13.5, color: Ds.ink)),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_horiz, size: 18),
            onSelected: (v) {
              if (v == 'add') _addSpecialty(f, d);
              if (v == 'rename') _renameDepartment(f, d);
              if (v == 'delete') _deleteDepartment(f, d);
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'add', child: Text('إضافة شعبة')),
              PopupMenuItem(value: 'rename', child: Text('تغيير الاسم')),
              PopupMenuItem(value: 'delete', child: Text('حذف')),
            ],
          ),
        ]),
        for (final y in years) ...[
          const SizedBox(height: 6),
          Text(y, style: TextStyle(fontFamily: Ds.fontFamily, fontSize: 12, fontWeight: FontWeight.w700, color: Ds.teal)),
          const SizedBox(height: 4),
          for (final s in byYear[y]!) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(children: [
                const SizedBox(width: 8),
                Expanded(
                  child: Text('• ${s.name}',
                      style: TextStyle(fontFamily: Ds.fontFamily, fontSize: 13, color: Ds.body)),
                ),
                InkWell(
                  onTap: () => _editYear(f, d, s),
                  child: Padding(padding: const EdgeInsets.all(6), child: Icon(Icons.event_outlined, size: 16, color: Ds.muted)),
                ),
                InkWell(
                  onTap: () => _renameSpecialty(f, d, s),
                  child: Padding(padding: const EdgeInsets.all(6), child: Icon(Icons.edit_outlined, size: 16, color: Ds.muted)),
                ),
                InkWell(
                  onTap: () => _deleteSpecialty(f, d, s),
                  child: Padding(padding: const EdgeInsets.all(6), child: Icon(Icons.delete_outline, size: 16, color: AppColors.bad)),
                ),
              ]),
            ),
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: _groupsBlock(f, s),
          ),
          ],
        ],
      ]),
    );
  }
}
