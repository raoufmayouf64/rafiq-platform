import 'package:material_ui/material_ui.dart';

import '../design_system.dart';
import '../models.dart';
import '../structure.dart';

/// Picks one specialty out of the university tree, three taps deep:
/// الكلية ← القسم ← الشعبة. Returns null when the sheet is dismissed.
Future<StructureOption?> pickStructureSpecialty(
  BuildContext context,
  UniStructure s, {
  String facultyId = '',
  String departmentId = '',
}) {
  return showModalBottomSheet<StructureOption>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Ds.card,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (_) => _StructurePicker(
      structure: s,
      facultyId: facultyId,
      departmentId: departmentId,
    ),
  );
}

class _StructurePicker extends StatefulWidget {
  final UniStructure structure;
  final String facultyId, departmentId;
  const _StructurePicker({required this.structure, this.facultyId = '', this.departmentId = ''});

  @override
  State<_StructurePicker> createState() => _StructurePickerState();
}

class _StructurePickerState extends State<_StructurePicker> {
  late String faculty = widget.facultyId;
  late String department = widget.departmentId;

  @override
  Widget build(BuildContext context) {
    final s = widget.structure;
    final fac = s.faculty(faculty);
    final dep = s.department(department);
    final title = dep != null ? dep.name : (fac != null ? fac.name : 'اختر من الهيكل');

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.8),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                if (faculty.isNotEmpty)
                  IconButton(
                    icon: const Icon(Icons.chevron_right),
                    tooltip: 'رجوع',
                    onPressed: () => setState(() {
                      if (department.isNotEmpty) {
                        department = '';
                      } else {
                        faculty = '';
                      }
                    }),
                  ),
                Expanded(child: Text(title, style: Ds.h3, textAlign: TextAlign.start)),
                IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
              ]),
              const SizedBox(height: 6),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    if (faculty.isEmpty)
                      for (final f in s.faculties.where((f) => f.active))
                        _row(
                          f.name,
                          subtitle: '${f.type} · ${f.departments.where((d) => d.active).length} قسم',
                          onTap: () => setState(() => faculty = f.id),
                        )
                    else if (department.isEmpty)
                      for (final d in (s.faculty(faculty)?.departments ?? const <DepNode>[]).where((d) => d.active))
                        _row(
                          d.name,
                          subtitle: '${d.specialties.where((x) => x.active).length} تخصص',
                          onTap: () => setState(() => department = d.id),
                        )
                    else
                      for (final sp in s.specialtiesOf(department))
                        _row(
                          sp.name,
                          subtitle: [if (sp.year.isNotEmpty) sp.year, if (sp.cycle.isNotEmpty) sp.cycle].join(' · '),
                          onTap: () => Navigator.pop(
                            context,
                            StructureOption(
                              facultyId: faculty,
                              departmentId: department,
                              specialty: sp,
                              path: [fac?.name ?? '', dep?.name ?? '', if (sp.year.isNotEmpty) sp.year, sp.name].join(' ← '),
                            ),
                          ),
                        ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _row(String label, {String subtitle = '', required VoidCallback onTap}) => Container(
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          borderRadius: const BorderRadius.all(Ds.rCard),
          border: Border.all(color: Ds.line),
        ),
        child: Material(
          color: Ds.card,
          borderRadius: const BorderRadius.all(Ds.rCard),
          child: InkWell(
            borderRadius: const BorderRadius.all(Ds.rCard),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(label,
                        style: TextStyle(
                            fontFamily: Ds.fontFamily, fontWeight: FontWeight.w800, fontSize: 13.5, color: Ds.ink)),
                    if (subtitle.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(subtitle, style: TextStyle(fontFamily: Ds.fontFamily, fontSize: 11.5, color: Ds.muted)),
                    ],
                  ]),
                ),
                const SizedBox(width: 8),
                Icon(Icons.chevron_left, size: 18, color: Ds.muted),
              ]),
            ),
          ),
        ),
      );
}


/// One answer at a time: الكلية ← القسم ← السنة ← التخصص/الشعبة. Each selector
/// opens its own list and stays disabled until the one before it is answered;
/// changing an earlier answer clears everything after it. There is no free text
/// anywhere in it.
class StructurePath {
  final String facultyId, departmentId, year, specialtyId, group;
  const StructurePath(
      {this.facultyId = '', this.departmentId = '', this.year = '', this.specialtyId = '', this.group = ''});
}

class StructureSelectors extends StatelessWidget {
  final UniStructure structure;
  final StructurePath value;
  final ValueChanged<StructurePath> onChanged;
  final String facultyLabel;
  /// A student picks his group here; a teacher's module settings do not.
  final bool showGroup;

  const StructureSelectors({
    super.key,
    required this.structure,
    required this.value,
    required this.onChanged,
    this.facultyLabel = 'الكلية',
    this.showGroup = true,
  });

  static const noYear = '__none__';

  @override
  Widget build(BuildContext context) {
    final s = structure;
    final fac = s.faculty(value.facultyId);
    final isBranch = value.specialtyId.isNotEmpty && s.isBranch(value.specialtyId);
    final branch = isBranch ? s.specialty(value.specialtyId) : null;
    final dep = value.departmentId.isEmpty ? null : s.department(value.departmentId);
    final spec = value.specialtyId.isEmpty ? null : s.specialty(value.specialtyId);

    final branches = s.branchesOf(value.facultyId);
    final departments = fac == null ? const <DepNode>[] : fac.departments.where((d) => d.active).toList();

    final years = <String>[];
    if (dep != null) {
      years.addAll(dep.specialties.where((x) => x.active).map((x) => x.year).toSet());
      years.sort((a, b) {
        if (a.isEmpty) return 1;
        if (b.isEmpty) return -1;
        final ia = kYears.indexOf(a), ib = kYears.indexOf(b);
        return (ia < 0 ? 99 : ia).compareTo(ib < 0 ? 99 : ib);
      });
    }
    final specs = dep == null ? const <SpecNode>[] : dep.specialties.where((x) => x.active && x.year == value.year).toList();

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _selector(
        label: facultyLabel,
        hint: 'اختر $facultyLabel',
        chosen: fac?.name ?? '',
        enabled: true,
        onTap: () async {
          final id = await _choose(context, facultyLabel,
              [for (final f in s.faculties.where((f) => f.active)) _Choice(f.id, f.name, f.type)], current: value.facultyId);
          if (id == null) return;
          onChanged(StructurePath(facultyId: id));
        },
      ),
      _selector(
        label: 'القسم أو الجذع المشترك',
        hint: 'اختر القسم أو الجذع',
        chosen: branch?.name ?? dep?.name ?? '',
        enabled: fac != null,
        onTap: () async {
          final id = await _choose(
            context,
            'القسم أو الجذع المشترك',
            [
              for (final b in branches) _Choice('b:${b.id}', b.name, [if (b.year.isNotEmpty) b.year, 'جذع مشترك'].join(' · ')),
              for (final d in departments)
                _Choice('d:${d.id}', d.name, '${d.specialties.where((x) => x.active).length} شعبة'),
            ],
            current: branch != null ? 'b:${branch.id}' : (dep != null ? 'd:${dep.id}' : ''),
          );
          if (id == null) return;
          if (id.startsWith('b:')) {
            final b = s.specialty(id.substring(2));
            onChanged(StructurePath(facultyId: value.facultyId, year: b?.year ?? '', specialtyId: id.substring(2)));
          } else {
            onChanged(StructurePath(facultyId: value.facultyId, departmentId: id.substring(2)));
          }
        },
      ),
      if (branch == null) ...[
        _selector(
          label: 'السنة',
          hint: 'اختر السنة',
          chosen: value.specialtyId.isEmpty ? '' : (value.year.isEmpty ? 'بلا سنة' : value.year),
          enabled: dep != null && years.isNotEmpty,
          onTap: () async {
            final id = await _choose(context, 'السنة',
                [for (final y in years) _Choice(y.isEmpty ? noYear : y, y.isEmpty ? 'بلا سنة' : y, '')],
                current: value.specialtyId.isEmpty ? '' : (value.year.isEmpty ? noYear : value.year));
            if (id == null) return;
            onChanged(StructurePath(
                facultyId: value.facultyId, departmentId: value.departmentId, year: id == noYear ? '' : id));
          },
        ),
        _selector(
          label: 'التخصص / الشعبة',
          hint: 'اختر التخصص',
          chosen: dep != null && spec != null ? spec.name : '',
          enabled: dep != null && (value.year.isNotEmpty || years.contains('')),
          onTap: () async {
            final id = await _choose(
                context,
                'التخصص / الشعبة',
                [
                  for (final sp in specs)
                    _Choice(sp.id, sp.name, [if (sp.cycle.isNotEmpty) sp.cycle, if (sp.year.isNotEmpty) sp.year].join(' · '))
                ],
                current: value.specialtyId);
            if (id == null) return;
            onChanged(StructurePath(
                facultyId: value.facultyId, departmentId: value.departmentId, year: value.year, specialtyId: id));
          },
        ),
      ],
      // The group field belongs to the student's sign-up, not to a teacher's
      // module settings: a module's groups are chosen on «أفواج» and carried by
      // each student's own row. An empty picker in the settings read as "my
      // groups are missing", so the settings screen turns it off.
      if (showGroup && spec != null && s.groupsOf(spec.id).isNotEmpty)
        _selector(
          label: 'الفوج',
          hint: 'اختر الفوج',
          chosen: value.group,
          enabled: true,
          onTap: () async {
            final g = await _choose(context, 'الفوج', [for (final x in s.groupsOf(spec.id)) _Choice(x, x, '')],
                current: value.group);
            if (g == null) return;
            onChanged(StructurePath(
                facultyId: value.facultyId,
                departmentId: value.departmentId,
                year: value.year,
                specialtyId: value.specialtyId,
                group: g));
          },
        ),
      if (spec != null) ...[
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: Ds.pale,
            borderRadius: const BorderRadius.all(Ds.rCard),
            border: Border.all(color: Ds.line),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                child: Text('موقعك في الجامعة',
                    style: TextStyle(fontFamily: Ds.fontFamily, fontSize: 11.5, fontWeight: FontWeight.w700, color: Ds.muted)),
              ),
              InkWell(
                onTap: () => onChanged(const StructurePath()),
                borderRadius: const BorderRadius.all(Ds.rCard),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  child: Text('تغيير',
                      style: TextStyle(fontFamily: Ds.fontFamily, fontSize: 12, fontWeight: FontWeight.w800, color: Ds.teal)),
                ),
              ),
            ]),
            const SizedBox(height: 6),
            Text(s.pathOf(spec.id),
                style: TextStyle(fontFamily: Ds.fontFamily, fontSize: 13, fontWeight: FontWeight.w800, color: Ds.ink, height: 1.6)),
          ]),
        ),
      ],
    ]);
  }

  Widget _selector({
    required String label,
    required String hint,
    required String chosen,
    required bool enabled,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Opacity(
        opacity: enabled ? 1 : 0.55,
        child: Material(
          color: Ds.card,
          borderRadius: const BorderRadius.all(Ds.rCard),
          child: InkWell(
            borderRadius: const BorderRadius.all(Ds.rCard),
            onTap: enabled ? onTap : null,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                borderRadius: const BorderRadius.all(Ds.rCard),
                color: chosen.isEmpty ? Ds.card : Ds.pale,
                border: Border.all(color: chosen.isEmpty ? Ds.line : Ds.teal.withValues(alpha: 0.45)),
              ),
              child: Row(children: [
                Icon(
                  chosen.isNotEmpty
                      ? Icons.check_circle
                      : (enabled ? Icons.expand_more : Icons.lock_outline),
                  size: chosen.isNotEmpty ? 20 : 18,
                  color: chosen.isNotEmpty ? Ds.teal : (enabled ? Ds.teal : Ds.muted),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(label,
                        style: TextStyle(fontFamily: Ds.fontFamily, fontSize: 11, fontWeight: FontWeight.w700, color: Ds.muted)),
                    const SizedBox(height: 2),
                    Text(chosen.isEmpty ? hint : chosen,
                        style: TextStyle(
                            fontFamily: Ds.fontFamily,
                            fontSize: 13.5,
                            fontWeight: chosen.isEmpty ? FontWeight.w500 : FontWeight.w800,
                            color: chosen.isEmpty ? Ds.muted : Ds.ink)),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  Future<String?> _choose(BuildContext context, String title, List<_Choice> items, {String current = ''}) {
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Ds.card,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (_) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.8),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Expanded(child: Text(title, style: Ds.h3, textAlign: TextAlign.start)),
                IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
              ]),
              const SizedBox(height: 6),
              Flexible(
                child: items.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text('لا يوجد اختيار هنا بعد.',
                            style: TextStyle(fontFamily: Ds.fontFamily, fontSize: 12.5, color: Ds.muted)),
                      )
                    : ListView(shrinkWrap: true, children: [
                        for (final it in items)
                          Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            decoration: BoxDecoration(
                              color: it.id == current ? Ds.pale : Ds.card,
                              borderRadius: const BorderRadius.all(Ds.rCard),
                              border: Border.all(color: it.id == current ? Ds.teal.withValues(alpha: 0.5) : Ds.line),
                            ),
                            child: Material(
                              color: it.id == current ? Ds.pale : Ds.card,
                              borderRadius: const BorderRadius.all(Ds.rCard),
                              child: InkWell(
                                borderRadius: const BorderRadius.all(Ds.rCard),
                                onTap: () => Navigator.pop(context, it.id),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                  child: Row(children: [
                                    Expanded(
                                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                        Text(it.name,
                                            style: TextStyle(
                                                fontFamily: Ds.fontFamily,
                                                fontWeight: FontWeight.w800,
                                                fontSize: 13.5,
                                                color: Ds.ink)),
                                        if (it.note.isNotEmpty) ...[
                                          const SizedBox(height: 3),
                                          Text(it.note,
                                              style: TextStyle(fontFamily: Ds.fontFamily, fontSize: 11.5, color: Ds.muted)),
                                        ],
                                      ]),
                                    ),
                                    if (it.id == current) Icon(Icons.check, size: 18, color: Ds.teal),
                                  ]),
                                ),
                              ),
                            ),
                          ),
                      ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _Choice {
  final String id, name, note;
  const _Choice(this.id, this.name, this.note);
}
