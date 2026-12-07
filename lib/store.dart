import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'calc.dart';
import 'models.dart';

/// Public, PII-free projection of one student for the student portal.
Map<String, dynamic> portalRecord(Snapshot s, Student st) {
  final g = s.grades[st.id] ?? const ManualGrades();
  final sessions = <String, String>{};
  for (final x in s.sessions) {
    sessions['${x.number}'] = Calc.statusOf(s, st.id, x.id).name;
  }
  return {
    'firstName': st.firstName,
    'group': st.group,
    'gk': Student.groupKey(st.group),
    'attendanceRate': Calc.attendanceRate(s, st.id),
    'sessions': sessions,
    'research': g.research,
    'researchInfo': _researchInfo(s, st.id),
    'exam1': g.exam1,
    'exam2': g.exam2,
    'participation': g.participation,
    'attendancePoints': Calc.attendancePoints(s, st.id),
    'average': Calc.average(s, st.id),
  };
}


Map<String, dynamic>? _researchInfo(Snapshot s, String studentId) {
  final r = Calc.researchOfStudent(s, studentId);
  if (r == null || !(r.notified || r.mark != null)) return null;
  return {
    'notified': r.notified,
    'title': r.title,
    'due': r.due,
    'status': r.status.name,
    'mark': r.mark,
  };
}

String newPortalCode() {
  const chars = 'abcdefghjkmnpqrstuvwxyz23456789';
  final r = Random.secure();
  return List.generate(8, (_) => chars[r.nextInt(chars.length)]).join();
}

abstract class DataStore {
  Stream<Snapshot> watch();

  Future<void> saveCourse(Course c);
  Future<void> saveStudent(Student s);
  Future<void> deleteStudent(String id);
  Future<void> replaceStudents(List<Student> list, {required bool replace});
  Future<void> addSession(Session s);
  Future<void> deleteSession(String id);
  Future<void> setAttendance(String studentId, String sessionId, AttStatus st);
  Future<void> setAllPresent(String sessionId, List<String> studentIds);
  Future<void> saveGrades(String studentId, ManualGrades g);
  Future<void> clearRecords();

  /// Teacher: submitted research files of this module, by registration number.
  Future<Map<String, Submission>> listSubmissions(String code);

  /// Writes the PII-free projection. Returns the number of records written.
  Future<int> syncPortal(Snapshot s);

  /// Creates a fresh portal code and moves the portal to it.
  Future<String> regeneratePortalCode(Snapshot s);

  /// Removes the account binding of one registration number so the real
  /// student can claim it again.
  Future<void> resetClaim(String code, String regNo);

  /// Students waiting for the teacher's approval on this module.
  Future<List<JoinRequest>> listRequests(String code);

  /// Approves a request: binds the student's account to his record.
  Future<void> approveRequest(String code, JoinRequest r);

  /// Rejects (deletes) a request. The student may ask again.
  Future<void> rejectRequest(String code, String uid);
}

/// In-memory store used by tests and screenshot renders.
class MemoryStore implements DataStore {
  Snapshot _s;
  final _c = StreamController<Snapshot>.broadcast();
  int _n = 0;
  int portalWrites = 0;

  MemoryStore([Snapshot? initial]) : _s = initial ?? const Snapshot();

  void _emit(Snapshot s) {
    _s = s;
    _c.add(s);
  }

  String _id() => 'm${_n++}';

  final Map<String, Submission> submissionsByReg = {};
  @override
  Future<Map<String, Submission>> listSubmissions(String code) async => Map.of(submissionsByReg);

  @override
  Stream<Snapshot> watch() async* {
    yield _s;
    yield* _c.stream;
  }

  @override
  Future<void> saveCourse(Course c) async => _emit(Snapshot(
      course: c,
      students: _s.students,
      sessions: _s.sessions,
      attendance: _s.attendance,
      grades: _s.grades));

  @override
  Future<void> saveStudent(Student st) async {
    final id = st.id.isEmpty ? _id() : st.id;
    final list = [..._s.students.where((x) => x.id != id)];
    list.add(Student(
        id: id,
        regNo: st.regNo,
        firstName: st.firstName,
        lastName: st.lastName,
        group: st.group,
        specialty: st.specialty,
        year: st.year,
        email: st.email,
        phone: st.phone));
    list.sort((a, b) => a.regNo.compareTo(b.regNo));
    _emit(_with(students: list));
  }

  Snapshot _with({
    Course? course,
    List<Student>? students,
    List<Session>? sessions,
    Map<String, Map<String, AttStatus>>? attendance,
    Map<String, ManualGrades>? grades,
  }) =>
      Snapshot(
        course: course ?? _s.course,
        students: students ?? _s.students,
        sessions: sessions ?? _s.sessions,
        attendance: attendance ?? _s.attendance,
        grades: grades ?? _s.grades,
      );

  @override
  Future<void> deleteStudent(String id) async {
    _emit(_with(
      students: _s.students.where((x) => x.id != id).toList(),
      attendance: {..._s.attendance}..remove(id),
      grades: {..._s.grades}..remove(id),
    ));
  }

  @override
  Future<void> replaceStudents(List<Student> list, {required bool replace}) async {
    final base = replace ? <Student>[] : [..._s.students];
    for (final st in list) {
      base.removeWhere((x) => x.regNo == st.regNo);
      base.add(Student(
          id: _id(),
          regNo: st.regNo,
          firstName: st.firstName,
          lastName: st.lastName,
          group: st.group,
          specialty: st.specialty,
          year: st.year));
    }
    base.sort((a, b) => a.regNo.compareTo(b.regNo));
    _emit(_with(
      students: base,
      attendance: replace ? {} : null,
      grades: replace ? {} : null,
    ));
  }

  @override
  Future<void> addSession(Session s) async {
    final list = [..._s.sessions, Session(id: _id(), number: s.number, date: s.date)];
    list.sort((a, b) => a.number.compareTo(b.number));
    _emit(_with(sessions: list));
  }

  @override
  Future<void> deleteSession(String id) async {
    final att = _s.attendance.map(
        (k, v) => MapEntry(k, {...v}..remove(id)));
    _emit(_with(sessions: _s.sessions.where((x) => x.id != id).toList(), attendance: att));
  }

  @override
  Future<void> setAttendance(String studentId, String sessionId, AttStatus st) async {
    final att = {..._s.attendance};
    att[studentId] = {...?att[studentId], sessionId: st};
    _emit(_with(attendance: att));
  }

  @override
  Future<void> setAllPresent(String sessionId, List<String> studentIds) async {
    final att = {..._s.attendance};
    for (final id in studentIds) {
      att[id] = {...?att[id], sessionId: AttStatus.present};
    }
    _emit(_with(attendance: att));
  }

  @override
  Future<void> saveGrades(String studentId, ManualGrades g) async {
    _emit(_with(grades: {..._s.grades, studentId: g}));
  }

  @override
  Future<void> clearRecords() async => _emit(_with(sessions: [], attendance: {}, grades: {}));

  @override
  Future<int> syncPortal(Snapshot s) async {
    portalWrites = s.students.length;
    return s.students.length;
  }

  final List<JoinRequest> requests = [];
  final List<String> approved = [];
  @override
  Future<List<JoinRequest>> listRequests(String code) async => List.of(requests);
  @override
  Future<void> approveRequest(String code, JoinRequest r) async {
    approved.add(r.bac);
    requests.removeWhere((e) => e.uid == r.uid);
  }

  @override
  Future<void> rejectRequest(String code, String uid) async => requests.removeWhere((e) => e.uid == uid);

  final List<String> claimResets = [];
  @override
  Future<void> resetClaim(String code, String regNo) async => claimResets.add(Student.regKeyOf(regNo));

  @override
  Future<String> regeneratePortalCode(Snapshot s) async {
    final code = newPortalCode();
    await saveCourse(s.course.copyWith(portalCode: code));
    return code;
  }
}

/// Firestore-backed store. Layout:
/// users/{uid}/private/course, users/{uid}/students|sessions|attendance|grades/{id}
/// portals/{code} and portals/{code}/records/{regKey}
class FirestoreStore implements DataStore {
  final String uid;
  final FirebaseFirestore db;

  FirestoreStore(this.uid, {FirebaseFirestore? firestore})
      : db = firestore ?? FirebaseFirestore.instance;

  DocumentReference<Map<String, dynamic>> get _root => db.collection('users').doc(uid);
  CollectionReference<Map<String, dynamic>> _col(String n) => _root.collection(n);
  DocumentReference<Map<String, dynamic>> get _courseDoc =>
      _col('private').doc('course');

  @override
  Future<Map<String, Submission>> listSubmissions(String code) async {
    if (code.isEmpty) return {};
    final q = await FirebaseFirestore.instance.collection('portals').doc(code).collection('submissions').get();
    return {for (final d in q.docs) d.id: Submission.fromMap(d.data())};
  }

  @override
  Stream<Snapshot> watch() {
    late StreamController<Snapshot> ctl;
    final subs = <StreamSubscription>[];
    var course = const Course();
    var students = <Student>[];
    var sessions = <Session>[];
    var attendance = <String, Map<String, AttStatus>>{};
    var grades = <String, ManualGrades>{};
    final ready = <String>{};

    void emit(String part) {
      ready.add(part);
      if (ready.length < 5 || ctl.isClosed) return;
      ctl.add(Snapshot(
        course: course,
        students: students,
        sessions: sessions,
        attendance: attendance,
        grades: grades,
      ));
    }

    ctl = StreamController<Snapshot>(
      onListen: () {
        subs.add(_courseDoc.snapshots().listen((d) {
          course = d.exists ? Course.fromMap(d.data()!) : const Course();
          emit('course');
        }, onError: ctl.addError));
        subs.add(_col('students').snapshots().listen((q) {
          students = q.docs.map((d) => Student.fromMap(d.id, d.data())).toList()
            ..sort((a, b) => a.regNo.compareTo(b.regNo));
          emit('students');
        }, onError: ctl.addError));
        subs.add(_col('sessions').snapshots().listen((q) {
          sessions = q.docs.map((d) => Session.fromMap(d.id, d.data())).toList()
            ..sort((a, b) => a.number.compareTo(b.number));
          emit('sessions');
        }, onError: ctl.addError));
        subs.add(_col('attendance').snapshots().listen((q) {
          attendance = {
            for (final d in q.docs)
              d.id: {
                for (final e in Map<String, dynamic>.from(d.data()['s'] ?? {}).entries)
                  e.key: AttStatusX.parse(e.value as String?)
              }
          };
          emit('attendance');
        }, onError: ctl.addError));
        subs.add(_col('grades').snapshots().listen((q) {
          grades = {for (final d in q.docs) d.id: ManualGrades.fromMap(d.data())};
          emit('grades');
        }, onError: ctl.addError));
      },
      onCancel: () async {
        for (final s in subs) {
          await s.cancel();
        }
      },
    );
    return ctl.stream;
  }

  @override
  Future<void> saveCourse(Course c) => _courseDoc.set(c.toMap());

  @override
  Future<void> saveStudent(Student s) {
    final ref = s.id.isEmpty ? _col('students').doc() : _col('students').doc(s.id);
    return ref.set(s.toMap());
  }

  @override
  Future<void> deleteStudent(String id) async {
    final b = db.batch();
    b.delete(_col('students').doc(id));
    b.delete(_col('attendance').doc(id));
    b.delete(_col('grades').doc(id));
    await b.commit();
  }

  Future<void> _deleteAll(String col) async {
    final q = await _col(col).get();
    for (var i = 0; i < q.docs.length; i += 400) {
      final b = db.batch();
      for (final d in q.docs.skip(i).take(400)) {
        b.delete(d.reference);
      }
      await b.commit();
    }
  }

  @override
  Future<void> replaceStudents(List<Student> list, {required bool replace}) async {
    if (replace) {
      await _deleteAll('students');
      await _deleteAll('attendance');
      await _deleteAll('grades');
    }
    final existing = replace
        ? <String, String>{}
        : {
            for (final d in (await _col('students').get()).docs)
              (d.data()['regNo'] ?? '').toString(): d.id
          };
    for (var i = 0; i < list.length; i += 400) {
      final b = db.batch();
      for (final st in list.skip(i).take(400)) {
        final id = existing[st.regNo];
        final ref = id != null ? _col('students').doc(id) : _col('students').doc();
        b.set(ref, st.toMap());
      }
      await b.commit();
    }
  }

  @override
  Future<void> addSession(Session s) => _col('sessions').doc().set(s.toMap());

  @override
  Future<void> deleteSession(String id) async {
    await _col('sessions').doc(id).delete();
    final q = await _col('attendance').get();
    final b = db.batch();
    for (final d in q.docs) {
      final m = Map<String, dynamic>.from(d.data()['s'] ?? {});
      if (m.containsKey(id)) {
        b.update(d.reference, {'s.$id': FieldValue.delete()});
      }
    }
    await b.commit();
  }

  @override
  Future<void> setAttendance(String studentId, String sessionId, AttStatus st) =>
      _col('attendance').doc(studentId).set({
        's': {sessionId: st.name}
      }, SetOptions(merge: true));

  @override
  Future<void> setAllPresent(String sessionId, List<String> studentIds) async {
    for (var i = 0; i < studentIds.length; i += 400) {
      final b = db.batch();
      for (final id in studentIds.skip(i).take(400)) {
        b.set(
            _col('attendance').doc(id),
            {
              's': {sessionId: AttStatus.present.name}
            },
            SetOptions(merge: true));
      }
      await b.commit();
    }
  }

  @override
  Future<void> saveGrades(String studentId, ManualGrades g) =>
      _col('grades').doc(studentId).set(g.toMap());

  @override
  Future<void> clearRecords() async {
    await _deleteAll('sessions');
    await _deleteAll('attendance');
    await _deleteAll('grades');
  }

  DocumentReference<Map<String, dynamic>> _portal(String code) =>
      db.collection('portals').doc(code);

  @override
  Future<int> syncPortal(Snapshot s) async {
    final code = s.course.portalCode;
    if (code.isEmpty) throw StateError('no portal code');
    await _portal(code).set({
      'ownerUid': uid,
      'courseName': s.course.name,
      'announcements': s.course.announcements.map((a) => a.toMap()).toList(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    final groups = {for (final st in s.students) if (st.group.trim().isNotEmpty) st.group.trim()}.toList()..sort();
    if (s.course.name != 'اسم المقياس' && s.course.specialty.isNotEmpty && s.course.level.isNotEmpty && groups.isNotEmpty) {
      await db.collection('catalog').doc(uid).set({
        'module': s.course.name,
        'specialty': s.course.specialty,
        'year': s.course.level,
        'groups': groups,
        'code': code,
      });
    }
    final recs = _portal(code).collection('records');
    var n = 0;
    for (var i = 0; i < s.students.length; i += 5) {
      final b = db.batch();
      for (final st in s.students.skip(i).take(5)) {
        if (st.regKey.isEmpty) continue;
        b.set(recs.doc(st.regKey), portalRecord(s, st));
        n++;
      }
      await b.commit();
    }
    return n;
  }

  @override
  Future<void> resetClaim(String code, String regNo) =>
      _portal(code).collection('claims').doc(Student.regKeyOf(regNo)).delete();

  @override
  Future<List<JoinRequest>> listRequests(String code) async {
    final q = await _portal(code).collection('requests').get();
    return [
      for (final d in q.docs)
        JoinRequest(
          uid: d.id,
          bac: (d.data()['bac'] ?? '').toString(),
          name: (d.data()['name'] ?? '').toString(),
        )
    ];
  }

  @override
  Future<void> approveRequest(String code, JoinRequest r) async {
    // The claim is checked against the request, so create it first.
    await _portal(code).collection('claims').doc(r.bac).set({'uid': r.uid, 'name': r.name});
    await _portal(code).collection('requests').doc(r.uid).delete();
  }

  @override
  Future<void> rejectRequest(String code, String uid) => _portal(code).collection('requests').doc(uid).delete();

  @override
  Future<String> regeneratePortalCode(Snapshot s) async {
    final old = s.course.portalCode;
    final code = newPortalCode();
    if (old.isNotEmpty) {
      final q = await _portal(old).collection('records').get();
      for (var i = 0; i < q.docs.length; i += 400) {
        final b = db.batch();
        for (final d in q.docs.skip(i).take(400)) {
          b.delete(d.reference);
        }
        await b.commit();
      }
      await _portal(old).delete();
    }
    await saveCourse(s.course.copyWith(portalCode: code));
    return code;
  }
}
