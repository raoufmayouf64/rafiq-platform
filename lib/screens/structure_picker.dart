import 'package:material_ui/material_ui.dart';

import '../design_system.dart';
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
