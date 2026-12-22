import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuth;

import '../change_log.dart';
import '../exams.dart';
import '../models.dart';
import '../module_owners.dart';
import '../student_notes.dart';

/// The small features that live outside DataStore, on Firestore.
///
/// Each one keeps the shape its screen already expects, and the same privacy
/// the Supabase tables had: an exam belongs to the module that set it, a note
/// belongs to the module and to the student's registration number, and the
/// history of a module is read by its teacher and by the manager only.

String get _me => FirebaseAuth.instance.currentUser?.uid ?? '';

String _hhmm(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

DateTime? _time(Object? v) => v is Timestamp
    ? v.toDate()
    : (v is String ? DateTime.tryParse(v) : null);

/// Portal code → module name, read once per screen.
Future<Map<String, String>> _moduleNames(FirebaseFirestore db) async {
  try {
    final q = await db.collection('modules').get();
    return {
      for (final d in q.docs) d.id: (d.data()['name'] ?? '').toString(),
    };
  } catch (_) {
    return const {};
  }
}

// ---------------------------------------------------------------- exams

/// Exam sittings, in `exams/{id}`: one document per sitting, keyed by the
/// module's portal code. A teacher writes only in his own module, which the
/// rules check against the module document itself.
class FsExams implements ExamsApi {
  FsExams({FirebaseFirestore? firestore}) : db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore db;

  Exam _read(DocumentSnapshot<Map<String, dynamic>> d, [String moduleName = '']) {
    final m = d.data() ?? const <String, dynamic>{};
    final at = _time(m['at']) ?? DateTime.now();
    return Exam(
      id: d.id,
      group: (m['group'] ?? '').toString(),
      date: DateTime(at.year, at.month, at.day),
      start: _hhmm(at),
      minutes: (m['minutes'] as num?)?.toInt() ?? 90,
      room: (m['room'] ?? '').toString(),
      note: (m['note'] ?? '').toString(),
      moduleName: moduleName,
    );
  }

  @override
  Future<List<Exam>> list(String portalCode) async {
    final code = portalCode.trim();
    if (code.isEmpty) return const [];
    final q = await db.collection('exams').where('module', isEqualTo: code).get();
    final out = [for (final d in q.docs) _read(d)];
    out.sort((a, b) => a.at.compareTo(b.at));
    return out;
  }

  @override
  Future<void> save(String portalCode, Exam e) async {
    final code = portalCode.trim();
    if (code.isEmpty) throw StateError('no module');
    final fields = {
      'group': e.group,
      'at': Timestamp.fromDate(e.at),
      'minutes': e.minutes,
      'room': e.room,
      'note': e.note,
    };
    if (e.id.isEmpty) {
      await db.collection('exams').add({
        'module': code,
        ...fields,
        'by': _me,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } else {
      await db.collection('exams').doc(e.id).update(fields);
    }
  }

  @override
  Future<void> remove(Exam e) async {
    if (e.id.isEmpty) return;
    await db.collection('exams').doc(e.id).delete();
  }

  @override
  Future<List<Exam>> all() async {
    final q = await db.collection('exams').get();
    final names = await _moduleNames(db);
    final out = [
      for (final d in q.docs) _read(d, names[(d.data()['module'] ?? '').toString()] ?? ''),
    ];
    out.sort((a, b) => a.at.compareTo(b.at));
    return out;
  }
}

// ---------------------------------------------------------------- notes

/// Notes a teacher leaves on a student.
///
/// Each note is written twice, with the same id: once in the teacher's own
/// `users/{teacher}/notes`, which is how he lists it again, and once in the
/// student's `users/{student}/notes`, which is how the student reads it. The
/// rules let a teacher write into a student's notes only for a module he owns,
/// so the second copy cannot be forged.
class FsNotes implements NotesApi {
  FsNotes({FirebaseFirestore? firestore}) : db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore db;

  StudentNote _read(DocumentSnapshot<Map<String, dynamic>> d, [String moduleName = '']) {
    final m = d.data() ?? const <String, dynamic>{};
    return StudentNote(
      id: d.id,
      kind: (m['kind'] ?? 'mark').toString(),
      sessionId: (m['sessionId'] ?? '').toString(),
      body: (m['body'] ?? '').toString(),
      authorName: (m['authorName'] ?? '').toString(),
      at: _time(m['at'])?.toLocal(),
      moduleName: moduleName,
    );
  }

  /// The student's account, through the claim he holds on the module.
  Future<String> _uidOf(String portalCode, String reg) async {
    if (reg.isEmpty) return '';
    try {
      final d = await db
          .collection('portals')
          .doc(portalCode)
          .collection('claims')
          .doc(reg)
          .get(const GetOptions(source: Source.server));
      return (d.data()?['uid'] ?? '').toString();
    } catch (_) {
      return '';
    }
  }

  Future<String> _regOf(String studentId) async {
    final d = await db.collection('users').doc(_me).collection('students').doc(studentId).get();
    final m = d.data() ?? const <String, dynamic>{};
    return Student.regKeyOf((m['regNo'] ?? m['reg'] ?? '').toString());
  }

  @override
  Future<List<StudentNote>> forStudent(String portalCode, String studentId) async {
    final code = portalCode.trim();
    if (code.isEmpty || studentId.isEmpty) return const [];
    final q = await db
        .collection('users')
        .doc(_me)
        .collection('notes')
        .where('module', isEqualTo: code)
        .where('student', isEqualTo: studentId)
        .get();
    final out = [for (final d in q.docs) _read(d)];
    out.sort((a, b) => (b.at ?? DateTime(0)).compareTo(a.at ?? DateTime(0)));
    return out;
  }

  @override
  Future<void> add(String portalCode, String studentId, String body,
      {String kind = 'mark', String sessionId = ''}) async {
    final code = portalCode.trim();
    final text = body.trim();
    if (code.isEmpty || text.isEmpty) return;
    final reg = await _regOf(studentId);
    final studentUid = await _uidOf(code, reg);
    var name = '';
    try {
      final a = await db.collection('accounts').doc(_me).get();
      final m = a.data() ?? const <String, dynamic>{};
      name = '${m['first'] ?? ''} ${m['last'] ?? ''}'.trim();
    } catch (_) {
      name = '';
    }
    final mine = db.collection('users').doc(_me).collection('notes').doc();
    final data = {
      'module': code,
      'student': studentId,
      'reg': reg,
      'uid': studentUid,
      'kind': kind,
      'sessionId': sessionId,
      'body': text,
      'authorName': name,
      'by': _me,
      'at': FieldValue.serverTimestamp(),
    };
    await mine.set(data);
    if (studentUid.isNotEmpty && studentUid != _me) {
      try {
        await db.collection('users').doc(studentUid).collection('notes').doc(mine.id).set(data);
      } catch (_) {
        // The note stays in the teacher's own list; the student gets it the
        // next time his account can be reached.
      }
    }
  }

  @override
  Future<void> remove(StudentNote n) async {
    if (n.id.isEmpty) return;
    try {
      final d = await db.collection('users').doc(_me).collection('notes').doc(n.id).get();
      final studentUid = (d.data()?['uid'] ?? '').toString();
      await db.collection('users').doc(_me).collection('notes').doc(n.id).delete();
      if (studentUid.isNotEmpty && studentUid != _me) {
        await db.collection('users').doc(studentUid).collection('notes').doc(n.id).delete();
      }
    } catch (_) {
      // Nothing to undo: the note is either gone or was never there.
    }
  }

  @override
  Future<List<StudentNote>> mine() async {
    final q = await db.collection('users').doc(_me).collection('notes').get();
    final names = await _moduleNames(db);
    final out = [
      for (final d in q.docs) _read(d, names[(d.data()['module'] ?? '').toString()] ?? ''),
    ];
    out.sort((a, b) => (b.at ?? DateTime(0)).compareTo(a.at ?? DateTime(0)));
    return out;
  }
}

// ---------------------------------------------------------------- module owners

/// Which teacher owns which module, read from `modules` and `accounts`.
/// The manager attaches a teacher by writing `teacherId` on the module, which
/// only an admin may do.
class FsOwners implements OwnersApi {
  FsOwners({FirebaseFirestore? firestore}) : db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore db;

  String _ownerOf(Map<String, dynamic> m) =>
      (m['teacherId'] ?? m['ownerUid'] ?? m['createdBy'] ?? '').toString();

  @override
  Future<List<OwnedModule>> modules() async {
    final q = await db.collection('modules').get();
    final names = <String, String>{};
    try {
      final a = await db.collection('accounts').get();
      for (final d in a.docs) {
        final m = d.data();
        names[d.id] = '${m['first'] ?? ''} ${m['last'] ?? ''}'.trim();
      }
    } catch (_) {
      // A teacher's name is decoration here; the id is what matters.
    }
    final out = [
      for (final d in q.docs)
        OwnedModule(
          id: d.id,
          name: (d.data()['name'] ?? '').toString(),
          code: (d.data()['code'] ?? d.id).toString(),
          teacherId: _ownerOf(d.data()),
          teacherName: names[_ownerOf(d.data())] ?? '',
        ),
    ];
    out.sort((a, b) => a.name.compareTo(b.name));
    return out;
  }

  @override
  Future<List<TeacherOption>> teachers() async {
    final q = await db.collection('accounts').where('role', isEqualTo: 'teacher').get();
    final counts = <String, int>{};
    try {
      final mods = await db.collection('modules').get();
      for (final d in mods.docs) {
        final o = _ownerOf(d.data());
        if (o.isNotEmpty) counts[o] = (counts[o] ?? 0) + 1;
      }
    } catch (_) {
      // Counts are decoration too.
    }
    final out = [
      for (final d in q.docs)
        TeacherOption(
          id: d.id,
          name: '${d.data()['first'] ?? ''} ${d.data()['last'] ?? ''}'.trim(),
          email: (d.data()['email'] ?? '').toString(),
          modules: counts[d.id] ?? 0,
        ),
    ];
    out.sort((a, b) => a.name.compareTo(b.name));
    return out;
  }

  @override
  Future<void> assign(String moduleId, String teacherId) async {
    await db.collection('modules').doc(moduleId).update({'teacherId': teacherId});
  }
}

// ---------------------------------------------------------------- history

/// The module's own history, in `logs/{id}`.
///
/// Supabase wrote these from database triggers. Firestore has no triggers
/// without a paid function, so the app writes the line itself at the moment it
/// changes something, through [writeLog]. The rules still refuse an edit or a
/// delete, so a line once written stays as it was.
class FsLog implements ChangeLogApi {
  FsLog({FirebaseFirestore? firestore}) : db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore db;

  ChangeEntry _read(DocumentSnapshot<Map<String, dynamic>> d, [String moduleName = '']) {
    final m = d.data() ?? const <String, dynamic>{};
    return ChangeEntry(
      id: d.id,
      table: (m['tableName'] ?? '').toString(),
      action: (m['action'] ?? '').toString(),
      summary: (m['detail'] ?? '').toString(),
      moduleName: moduleName,
      at: _time(m['at'])?.toLocal(),
    );
  }

  @override
  Future<List<ChangeEntry>> forModule(String portalCode) async {
    final code = portalCode.trim();
    if (code.isEmpty) return const [];
    final q = await db.collection('logs').where('module', isEqualTo: code).get();
    final out = [for (final d in q.docs) _read(d)];
    out.sort((a, b) => (b.at ?? DateTime(0)).compareTo(a.at ?? DateTime(0)));
    return out;
  }

  @override
  Future<List<ChangeEntry>> all() async {
    final q = await db.collection('logs').get();
    final names = await _moduleNames(db);
    final out = [
      for (final d in q.docs) _read(d, names[(d.data()['module'] ?? '').toString()] ?? ''),
    ];
    out.sort((a, b) => (b.at ?? DateTime(0)).compareTo(a.at ?? DateTime(0)));
    return out.take(300).toList();
  }
}

/// One line of history, written where the change happens.
///
/// It never throws: a change must not fail because its note did.
Future<void> writeLog(
  String module,
  String table,
  String action,
  String target, {
  String detail = '',
  FirebaseFirestore? firestore,
}) async {
  final uid = _me;
  if (uid.isEmpty) return;
  try {
    final db = firestore ?? FirebaseFirestore.instance;
    await db.collection('logs').add({
      'module': module.trim(),
      'tableName': table,
      'action': action,
      'target': target,
      'detail': detail,
      'by': uid,
      'at': FieldValue.serverTimestamp(),
    });
  } catch (_) {
    // Nothing to say to the person: the screen already shows the change.
  }
}
