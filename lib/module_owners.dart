import 'data/fs_features.dart';
import 'data/sb.dart';

/// A module and the teacher it belongs to, or nobody.
class OwnedModule {
  const OwnedModule({required this.id, required this.name, this.code = '', this.teacherId = '', this.teacherName = ''});

  final String id;
  final String name;
  final String code;
  final String teacherId;
  final String teacherName;

  bool get orphan => teacherId.isEmpty;
}

/// A teacher the manager can attach a module to.
class TeacherOption {
  const TeacherOption({required this.id, required this.name, this.email = '', this.modules = 0});
  final String id;
  final String name;
  final String email;
  final int modules;
}

abstract class OwnersApi {
  Future<List<OwnedModule>> modules();
  Future<List<TeacherOption>> teachers();
  Future<void> assign(String moduleId, String teacherId);
}

OwnersApi Function()? ownersApiOverride;

OwnersApi ownersApi() => ownersApiOverride?.call() ?? (kUseSupabase ? _SbOwners() : FsOwners());

class _SbOwners implements OwnersApi {
  @override
  Future<List<OwnedModule>> modules() async {
    final rows = await sb.from('modules').select('id, name, portal_code, teacher_id').order('name');
    final people = await _people();
    return [
      for (final r in rows)
        OwnedModule(
          id: (r['id'] ?? '').toString(),
          name: (r['name'] ?? '').toString(),
          code: (r['portal_code'] ?? '').toString(),
          teacherId: (r['teacher_id'] ?? '').toString(),
          teacherName: people[(r['teacher_id'] ?? '').toString()] ?? '',
        )
    ];
  }

  Future<Map<String, String>> _people() async {
    final rows = await sb.from('profiles').select('id, email, first_name, last_name, role');
    final out = <String, String>{};
    for (final r in rows) {
      final n = '${r['last_name'] ?? ''} ${r['first_name'] ?? ''}'.trim();
      out[(r['id'] ?? '').toString()] = n.isEmpty ? (r['email'] ?? '').toString() : n;
    }
    return out;
  }

  @override
  Future<List<TeacherOption>> teachers() async {
    final rows = await sb.from('profiles').select('id, email, first_name, last_name, role, approved');
    final mods = await sb.from('modules').select('teacher_id');
    final counts = <String, int>{};
    for (final m in mods) {
      final t = (m['teacher_id'] ?? '').toString();
      if (t.isNotEmpty) counts[t] = (counts[t] ?? 0) + 1;
    }
    final out = <TeacherOption>[];
    for (final r in rows) {
      final role = (r['role'] ?? '').toString();
      if (role != 'teacher' && role != 'admin') continue;
      if (r['approved'] == false) continue;
      final n = '${r['last_name'] ?? ''} ${r['first_name'] ?? ''}'.trim();
      final id = (r['id'] ?? '').toString();
      out.add(TeacherOption(
        id: id,
        name: n.isEmpty ? (r['email'] ?? '').toString() : n,
        email: (r['email'] ?? '').toString(),
        modules: counts[id] ?? 0,
      ));
    }
    out.sort((a, b) => a.name.compareTo(b.name));
    return out;
  }

  @override
  Future<void> assign(String moduleId, String teacherId) async {
    await sb.from('modules').update({'teacher_id': teacherId}).eq('id', moduleId);
  }
}

/// The session-only store, for a preview or a build without the new backend.
class MemoryOwners implements OwnersApi {
  static final mods = <OwnedModule>[
    const OwnedModule(id: 'm1', name: 'منهجية البحث العلمي', code: 'k7m2xq4p', teacherId: 't1', teacherName: 'غزال عبد الرزاق'),
    const OwnedModule(id: 'm2', name: 'تحليل البيانات', code: 'p3n8zt2w'),
    const OwnedModule(id: 'm3', name: 'مناهج البحث', code: 'q9r4yv1s'),
  ];
  static final people = <TeacherOption>[
    const TeacherOption(id: 't1', name: 'غزال عبد الرزاق', email: 'abderrazzek.ghezal@univ-msila.dz', modules: 1),
    const TeacherOption(id: 't2', name: 'مايوف رؤوف', email: 'abderrazekghezal@univ-msila.dz'),
  ];

  @override
  Future<List<OwnedModule>> modules() async => [...mods];

  @override
  Future<List<TeacherOption>> teachers() async => [...people];

  @override
  Future<void> assign(String moduleId, String teacherId) async {
    final i = mods.indexWhere((m) => m.id == moduleId);
    if (i < 0) return;
    final t = people.firstWhere((p) => p.id == teacherId, orElse: () => people.first);
    mods[i] = OwnedModule(id: mods[i].id, name: mods[i].name, code: mods[i].code, teacherId: t.id, teacherName: t.name);
  }
}
