import 'data/fs_features.dart';
import 'data/sb.dart';

/// A note the teacher leaves on a student's mark, or on one absence, which
/// that student then reads. It is never a grade and never a decision: it is
/// the sentence a teacher would say at the desk and that a student forgets by
/// the time he gets home.
class StudentNote {
  const StudentNote({
    this.id = '',
    this.kind = 'mark',
    this.sessionId = '',
    required this.body,
    this.authorName = '',
    this.at,
    this.moduleName = '',
  });

  final String id;

  /// «mark» for a note about the marks, «absence» for one about a session.
  final String kind;
  final String sessionId;
  final String body;
  final String authorName;
  final DateTime? at;

  /// Filled when a list spans modules, which is the student's own view.
  final String moduleName;

  bool get isAbsence => kind == 'absence';

  static StudentNote fromRow(Map<String, dynamic> r) => StudentNote(
        id: (r['id'] ?? '').toString(),
        kind: (r['kind'] ?? 'mark').toString(),
        sessionId: (r['session_id'] ?? '').toString(),
        body: (r['body'] ?? '').toString(),
        at: DateTime.tryParse((r['at'] ?? '').toString())?.toLocal(),
        moduleName: r['modules'] is Map ? ((r['modules'] as Map)['name'] ?? '').toString() : '',
      );
}

abstract class NotesApi {
  /// The notes on one student in one module: what the teacher sees.
  Future<List<StudentNote>> forStudent(String portalCode, String studentId);
  Future<void> add(String portalCode, String studentId, String body, {String kind = 'mark', String sessionId = ''});
  Future<void> remove(StudentNote n);

  /// The notes about the signed-in student, across modules: what he reads.
  Future<List<StudentNote>> mine();
}

NotesApi Function()? notesApiOverride;

NotesApi notesApi() => notesApiOverride?.call() ?? (kUseSupabase ? _SbNotes() : FsNotes());

class _SbNotes implements NotesApi {
  Future<String?> _moduleId(String portalCode) async {
    final code = portalCode.trim();
    if (code.isEmpty) return null;
    final r = await sb.from('modules').select('id').eq('portal_code', code).maybeSingle();
    return r == null ? null : (r['id'] ?? '').toString();
  }

  @override
  Future<List<StudentNote>> forStudent(String portalCode, String studentId) async {
    final mid = await _moduleId(portalCode);
    if (mid == null) return const [];
    final rows = await sb
        .from('student_notes')
        .select()
        .eq('module_id', mid)
        .eq('student_id', studentId)
        .order('at', ascending: false);
    return [for (final r in rows) StudentNote.fromRow(r)];
  }

  @override
  Future<void> add(String portalCode, String studentId, String body, {String kind = 'mark', String sessionId = ''}) async {
    final mid = await _moduleId(portalCode);
    if (mid == null) throw StateError('no module');
    final uid = sb.auth.currentUser?.id ?? '';
    if (uid.isEmpty) throw StateError('not signed in');
    await sb.from('student_notes').insert({
      'module_id': mid,
      'student_id': studentId,
      'kind': kind,
      'session_id': sessionId.isEmpty ? null : sessionId,
      'body': body,
      'author': uid,
    });
  }

  @override
  Future<void> remove(StudentNote n) async {
    if (n.id.isEmpty) return;
    await sb.from('student_notes').delete().eq('id', n.id);
  }

  @override
  Future<List<StudentNote>> mine() async {
    final me = sb.auth.currentUser?.id ?? '';
    if (me.isEmpty) return const [];
    final st = await sb.from('students').select('id').eq('profile_id', me);
    final ids = [for (final r in st) (r['id'] ?? '').toString()];
    if (ids.isEmpty) return const [];
    final rows = await sb
        .from('student_notes')
        .select('*, modules(name)')
        .inFilter('student_id', ids)
        .order('at', ascending: false);
    return [for (final r in rows) StudentNote.fromRow(r)];
  }
}

/// The session-only store, for a preview or a build without the new backend.
class MemoryNotes implements NotesApi {
  static final _rows = <String, List<StudentNote>>{};
  static var _seq = 0;

  String _key(String code, String studentId) => '$code|$studentId';

  @override
  Future<List<StudentNote>> forStudent(String portalCode, String studentId) async =>
      [...(_rows[_key(portalCode, studentId)] ?? const <StudentNote>[])];

  @override
  Future<void> add(String portalCode, String studentId, String body, {String kind = 'mark', String sessionId = ''}) async {
    _rows.putIfAbsent(_key(portalCode, studentId), () => []).insert(
          0,
          StudentNote(id: 'mem-${++_seq}', kind: kind, sessionId: sessionId, body: body, at: DateTime.now()),
        );
  }

  @override
  Future<void> remove(StudentNote n) async {
    for (final list in _rows.values) {
      list.removeWhere((x) => x.id == n.id);
    }
  }

  @override
  Future<List<StudentNote>> mine() async => [for (final l in _rows.values) ...l];
}
