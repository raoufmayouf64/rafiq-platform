import 'package:cloud_firestore/cloud_firestore.dart';

import 'data/sb.dart';

import 'models.dart';

/// The university as one tree: كلية/معهد ← قسم ← سنة ← شعبة/تخصص.
///
/// It lives in a single document so the whole tree is one read, and one write
/// when the admin edits it. Nothing here is hardcoded: the app renders whatever
/// the document holds, and every level can be added, renamed or removed from
/// the admin screen.
///
/// No أفواج in this model. A group is a detail of a module's own roster, not a
/// level of the university.
class SpecNode {
  final String id, name;
  /// «ليسانس» أو «ماستر». Empty on an older node.
  final String cycle;
  /// «ليسانس 1»، «ماستر 2»... the year the student is in when this node starts.
  final String year;
  /// The stream this one branches from, or empty for a root.
  final String parentId;
  final int order;
  final bool active;
  /// Other spellings of the same specialty, so an account that typed one of
  /// them still lands on this node after the structure arrives.
  final List<String> aliases;
  /// The أفواج that hang off this branch. Not a level of the tree: a group is a
  /// slice of this branch's students, and the student picks one of these at
  /// sign-up instead of typing it.
  final List<String> groups;

  const SpecNode({
    required this.id,
    required this.name,
    this.cycle = '',
    this.year = '',
    this.parentId = '',
    this.order = 0,
    this.active = true,
    this.aliases = const [],
    this.groups = const [],
  });

  SpecNode copyWith({String? name, String? cycle, String? year, String? parentId, int? order, bool? active, List<String>? aliases, List<String>? groups}) =>
      SpecNode(
        id: id,
        name: name ?? this.name,
        cycle: cycle ?? this.cycle,
        year: year ?? this.year,
        parentId: parentId ?? this.parentId,
        order: order ?? this.order,
        active: active ?? this.active,
        aliases: aliases ?? this.aliases,
        groups: groups ?? this.groups,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'cycle': cycle,
        'year': year,
        'parentId': parentId,
        'order': order,
        'active': active,
        'aliases': aliases,
        if (groups.isNotEmpty) 'groups': groups,
      };

  factory SpecNode.fromMap(Map<String, dynamic> m) => SpecNode(
        id: (m['id'] ?? '').toString(),
        name: (m['name'] ?? '').toString(),
        cycle: (m['cycle'] ?? '').toString(),
        year: (m['year'] ?? '').toString(),
        parentId: (m['parentId'] ?? '').toString(),
        order: (m['order'] as num?)?.toInt() ?? 0,
        active: m['active'] != false,
        aliases: ((m['aliases'] as List?) ?? const []).map((e) => e.toString()).toList(),
        groups: ((m['groups'] as List?) ?? const []).map((e) => e.toString()).toList(),
      );
}

class DepNode {
  final String id, name;
  final int order;
  final bool active;
  final List<SpecNode> specialties;

  const DepNode({
    required this.id,
    required this.name,
    this.order = 0,
    this.active = true,
    this.specialties = const [],
  });

  DepNode copyWith({String? name, int? order, bool? active, List<SpecNode>? specialties}) => DepNode(
        id: id,
        name: name ?? this.name,
        order: order ?? this.order,
        active: active ?? this.active,
        specialties: specialties ?? this.specialties,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'order': order,
        'active': active,
        'specialties': specialties.map((s) => s.toMap()).toList(),
      };

  factory DepNode.fromMap(Map<String, dynamic> m) => DepNode(
        id: (m['id'] ?? '').toString(),
        name: (m['name'] ?? '').toString(),
        order: (m['order'] as num?)?.toInt() ?? 0,
        active: m['active'] != false,
        specialties: ((m['specialties'] as List?) ?? const [])
            .map((e) => SpecNode.fromMap(Map<String, dynamic>.from(e as Map)))
            .toList(),
      );
}

class FacNode {
  final String id, name;
  /// «كلية» أو «معهد».
  final String type;
  final int order;
  final bool active;
  final List<DepNode> departments;
  /// Branches that hang directly off the faculty, before any department: the
  /// common cores a first-year student picks. They are not departments, and the
  /// path they produce is «كلية … ← جذع مشترك … ← ليسانس 1».
  final List<SpecNode> branches;

  const FacNode({
    required this.id,
    required this.name,
    this.type = 'كلية',
    this.order = 0,
    this.active = true,
    this.departments = const [],
    this.branches = const [],
  });

  FacNode copyWith({String? name, String? type, int? order, bool? active, List<DepNode>? departments, List<SpecNode>? branches}) => FacNode(
        id: id,
        name: name ?? this.name,
        type: type ?? this.type,
        order: order ?? this.order,
        active: active ?? this.active,
        departments: departments ?? this.departments,
        branches: branches ?? this.branches,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'type': type,
        'order': order,
        'active': active,
        'departments': departments.map((d) => d.toMap()).toList(),
        if (branches.isNotEmpty) 'branches': branches.map((b) => b.toMap()).toList(),
      };

  factory FacNode.fromMap(Map<String, dynamic> m) => FacNode(
        id: (m['id'] ?? '').toString(),
        name: (m['name'] ?? '').toString(),
        type: (m['type'] ?? 'كلية').toString(),
        order: (m['order'] as num?)?.toInt() ?? 0,
        active: m['active'] != false,
        departments: ((m['departments'] as List?) ?? const [])
            .map((e) => DepNode.fromMap(Map<String, dynamic>.from(e as Map)))
            .toList(),
        branches: ((m['branches'] as List?) ?? const [])
            .map((e) => SpecNode.fromMap(Map<String, dynamic>.from(e as Map)))
            .toList(),
      );
}

/// The whole tree, with the lookups every screen needs.
class UniStructure {
  final String university;
  final List<FacNode> faculties;

  const UniStructure({this.university = 'جامعة محمد بوضياف – المسيلة', this.faculties = const []});

  static const UniStructure empty = UniStructure();

  bool get isEmpty => faculties.isEmpty;

  FacNode? faculty(String id) {
    for (final f in faculties) {
      if (f.id == id) return f;
    }
    return null;
  }

  DepNode? department(String id) {
    for (final f in faculties) {
      for (final d in f.departments) {
        if (d.id == id) return d;
      }
    }
    return null;
  }

  SpecNode? specialty(String id) {
    for (final f in faculties) {
      for (final b in f.branches) {
        if (b.id == id) return b;
      }
      for (final d in f.departments) {
        for (final s in d.specialties) {
          if (s.id == id) return s;
        }
      }
    }
    return null;
  }

  /// The branches a faculty carries directly, before any department.
  List<SpecNode> branchesOf(String facultyId) {
    final f = faculty(facultyId);
    return f == null ? const [] : f.branches.where((b) => b.active).toList();
  }

  /// The groups a branch carries, in the order the admin set them.
  List<String> groupsOf(String specialtyId) {
    final s = specialty(specialtyId);
    return s == null ? const [] : s.groups;
  }

  /// Whether this node is a faculty-level branch rather than a department's.
  bool isBranch(String specialtyId) {
    for (final f in faculties) {
      for (final b in f.branches) {
        if (b.id == specialtyId) return true;
      }
    }
    return false;
  }

  /// The faculty a department or a specialty hangs under.
  FacNode? facultyOf({String facultyId = '', String departmentId = '', String specialtyId = ''}) {
    final f = faculty(facultyId);
    if (f != null) return f;
    for (final fac in faculties) {
      for (final b in fac.branches) {
        if (b.id == specialtyId) return fac;
      }
      for (final d in fac.departments) {
        if (d.id == departmentId) return fac;
        for (final s in d.specialties) {
          if (s.id == specialtyId) return fac;
        }
      }
    }
    return null;
  }

  DepNode? departmentOf({String departmentId = '', String specialtyId = ''}) {
    final d = department(departmentId);
    if (d != null) return d;
    for (final f in faculties) {
      for (final dep in f.departments) {
        for (final s in dep.specialties) {
          if (s.id == specialtyId) return dep;
        }
      }
    }
    return null;
  }

  List<SpecNode> specialtiesOf(String departmentId) {
    final d = department(departmentId);
    return d == null ? const [] : d.specialties.where((s) => s.active).toList();
  }

  /// The specialty of a module or an account, resolved to its full path:
  /// «كلية … ← قسم … ← ليسانس 1 ← شعبة …». Empty when the id is unknown.
  String pathOf(String specialtyId, {String separator = ' ← '}) {
    if (specialtyId.isEmpty) return '';
    final s = specialty(specialtyId);
    if (s == null) return '';
    final fac = facultyOf(specialtyId: specialtyId);
    if (isBranch(specialtyId)) {
      return [
        if (fac != null) fac.name,
        s.name,
        if (s.year.isNotEmpty) s.year,
      ].join(separator);
    }
    final dep = departmentOf(specialtyId: specialtyId);
    final parts = <String>[
      if (fac != null) fac.name,
      if (dep != null) dep.name,
      if (s.year.isNotEmpty) s.year,
      s.name,
    ];
    return parts.join(separator);
  }

  /// Whether a text an account carries names this node, by its own name or by
  /// one of its aliases. Used only when one side has no id.
  bool matchesText(String specialtyId, String text) {
    final want = Student.matchKey(text);
    if (want.isEmpty) return false;
    final s = specialty(specialtyId);
    if (s == null) return false;
    if (Student.matchKey(s.name) == want) return true;
    for (final a in s.aliases) {
      if (Student.matchKey(a) == want) return true;
    }
    return false;
  }

  Map<String, dynamic> toMap() => {
        'university': university,
        'faculties': faculties.map((f) => f.toMap()).toList(),
      };

  factory UniStructure.fromMap(Map<String, dynamic> m) => UniStructure(
        university: (m['university'] ?? 'جامعة محمد بوضياف – المسيلة').toString(),
        faculties: ((m['faculties'] as List?) ?? const [])
            .map((e) => FacNode.fromMap(Map<String, dynamic>.from(e as Map)))
            .toList(),
      );
}

/// Reads and writes the tree. One document, one read, cached for the session.
class StructureSource {
  StructureSource._();

  static const String docPath = 'structure/university';

  static UniStructure? _cache;

  static UniStructure? get cached => _cache;

  static void setCache(UniStructure s) => _cache = s;

  static Future<UniStructure> load({bool force = false}) async {
    if (!force && _cache != null) return _cache!;
    try {
      final s = kUseSupabase ? await _loadSb() : await _loadFs();
      _cache = s;
      return s;
    } catch (_) {
      // No network, no permission, nothing written yet: the app keeps working
      // with the text it already has.
      return _cache ?? UniStructure.empty;
    }
  }

  static Future<UniStructure> _loadFs() async {
    final d = await FirebaseFirestore.instance.doc(docPath).get();
    return d.exists ? UniStructure.fromMap(d.data() ?? const {}) : UniStructure.empty;
  }

  /// The same tree, read from its four tables.
  static Future<UniStructure> _loadSb() async {
    final fs = await sb.from('faculties').select().order('ord');
    final ds = await sb.from('departments').select().order('ord');
    final bs = await sb.from('branches').select().order('ord');
    final ss = await sb.from('specialties').select().order('ord');

    SpecNode spec(Map<String, dynamic> r) => SpecNode(
          id: (r['id'] ?? '').toString(),
          name: (r['name'] ?? '').toString(),
          cycle: (r['cycle'] ?? '').toString(),
          year: (r['year'] ?? '').toString(),
          parentId: (r['parent_id'] ?? '').toString(),
          order: (r['ord'] as num?)?.toInt() ?? 0,
          active: r['active'] != false,
          aliases: [for (final e in (r['aliases'] as List? ?? const [])) e.toString()],
          groups: [for (final e in (r['groups'] as List? ?? const [])) e.toString()],
        );

    return UniStructure(
      faculties: [
        for (final f in fs)
          FacNode(
            id: (f['id'] ?? '').toString(),
            name: (f['name'] ?? '').toString(),
            type: (f['type'] ?? 'كلية').toString(),
            order: (f['ord'] as num?)?.toInt() ?? 0,
            active: f['active'] != false,
            branches: [
              for (final b in bs)
                if ((b['faculty_id'] ?? '').toString() == (f['id'] ?? '').toString()) spec(b)
            ],
            departments: [
              for (final d in ds)
                if ((d['faculty_id'] ?? '').toString() == (f['id'] ?? '').toString())
                  DepNode(
                    id: (d['id'] ?? '').toString(),
                    name: (d['name'] ?? '').toString(),
                    order: (d['ord'] as num?)?.toInt() ?? 0,
                    active: d['active'] != false,
                    specialties: [
                      for (final sp in ss)
                        if ((sp['department_id'] ?? '').toString() ==
                            (d['id'] ?? '').toString())
                          spec(sp)
                    ],
                  )
            ],
          )
      ],
    );
  }

  static Future<void> save(UniStructure s, {String by = ''}) async {
    if (kUseSupabase) {
      await _saveSb(s);
    } else {
      await FirebaseFirestore.instance.doc(docPath).set({
        ...s.toMap(),
        'updatedAt': FieldValue.serverTimestamp(),
        'updatedBy': by,
      });
    }
    _cache = s;
  }

  /// Writes the whole tree back: every node it holds goes in, and a node the
  /// admin removed goes out.
  static Future<void> _saveSb(UniStructure s) async {
    final fac = <Map<String, dynamic>>[];
    final dep = <Map<String, dynamic>>[];
    final bra = <Map<String, dynamic>>[];
    final spe = <Map<String, dynamic>>[];

    for (var i = 0; i < s.faculties.length; i++) {
      final f = s.faculties[i];
      fac.add({'id': f.id, 'name': f.name, 'type': f.type, 'ord': i, 'active': f.active});
      for (var j = 0; j < f.branches.length; j++) {
        final b = f.branches[j];
        bra.add({
          'id': b.id,
          'faculty_id': f.id,
          'name': b.name,
          'cycle': b.cycle,
          'year': b.year,
          'parent_id': b.parentId,
          'ord': j,
          'active': b.active,
          'aliases': b.aliases,
          'groups': b.groups,
        });
      }
      for (var k = 0; k < f.departments.length; k++) {
        final d = f.departments[k];
        dep.add({'id': d.id, 'faculty_id': f.id, 'name': d.name, 'ord': k, 'active': d.active});
        for (var n = 0; n < d.specialties.length; n++) {
          final sp = d.specialties[n];
          spe.add({
            'id': sp.id,
            'department_id': d.id,
            'name': sp.name,
            'cycle': sp.cycle,
            'year': sp.year,
            'parent_id': sp.parentId,
            'ord': n,
            'active': sp.active,
            'aliases': sp.aliases,
            'groups': sp.groups,
          });
        }
      }
    }

    Future<void> put(String table, List<Map<String, dynamic>> rows, String key) async {
      if (rows.isNotEmpty) {
        await sb.from(table).upsert(rows, onConflict: 'id');
      }
      final keep = {for (final r in rows) r['id'].toString()};
      final have = await sb.from(table).select('id');
      for (final r in have) {
        final id = (r['id'] ?? '').toString();
        if (!keep.contains(id)) await sb.from(table).delete().eq('id', id);
      }
    }

    await put('faculties', fac, 'id');
    await put('departments', dep, 'id');
    await put('branches', bra, 'id');
    await put('specialties', spe, 'id');
  }
}

/// Whether a module belongs to a student's specialty.
///
/// Ids first: when both sides carry one, they must be equal, and the node
/// carries the year so two branches that share a name never merge. When either
/// side has no id, the old text comparison decides, exactly as before, and a
/// node also answers to its aliases. That is what keeps an account that typed
/// «علوم انسانية» and a module published as «علوم انسانية واجتماعية» together.
bool specialtyFits({
  required String moduleId,
  required String moduleText,
  required String accountId,
  required String accountText,
  UniStructure? structure,
}) {
  if (moduleId.isNotEmpty && accountId.isNotEmpty) return moduleId == accountId;
  if (moduleId.isNotEmpty && structure != null && structure.matchesText(moduleId, accountText)) return true;
  return Student.matchKey(moduleText) == Student.matchKey(accountText);
}

/// A flat picker option: one specialty with the path that names it.
class StructureOption {
  final String facultyId, departmentId;
  final SpecNode specialty;
  final String path;
  const StructureOption({
    required this.facultyId,
    required this.departmentId,
    required this.specialty,
    required this.path,
  });
  String get id => specialty.id;
}

/// Every active specialty with its path, in tree order. What the pickers show.
List<StructureOption> structureOptions(UniStructure s) {
  final out = <StructureOption>[];
  for (final f in s.faculties.where((f) => f.active)) {
    for (final d in f.departments.where((d) => d.active)) {
      for (final sp in d.specialties.where((sp) => sp.active)) {
        out.add(StructureOption(
          facultyId: f.id,
          departmentId: d.id,
          specialty: sp,
          path: [f.name, d.name, if (sp.year.isNotEmpty) sp.year, sp.name].join(' ← '),
        ));
      }
    }
  }
  return out;
}
