import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'calc.dart';
import 'assignments.dart';
import 'data/fs_features.dart';
import 'models.dart';

/// Public, PII-free projection of one student for the student portal.
Map<String, dynamic> portalRecord(Snapshot s, Student st) {
  final g = s.grades[st.id] ?? const ManualGrades();
  // Only his own group's sessions: his record must not list another group's
  // classes, and it must agree with the rate the teacher sees.
  final sessions = <String, String>{};
  for (final x in Calc.sessionsOf(s, st.id)) {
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
    if (s.course.profName.trim().isNotEmpty || s.course.profBio.trim().isNotEmpty || s.course.profTitle.trim().isNotEmpty)
      'prof': {
        'name': s.course.profName.trim(),
        'bio': s.course.profBio.trim(),
        if (s.course.profTitle.trim().isNotEmpty) 'title': s.course.profTitle.trim(),
      },
  };
}


Map<String, dynamic>? _researchInfo(Snapshot s, String studentId) {
  final r = Calc.researchOfStudent(s, studentId);
  if (r == null || !(r.notified || r.mark != null)) return null;
  final mine = Calc.topicOfStudent(s, studentId);
  return {
    'topics': [if (mine != null) {'t': mine.topic.title, 'd': mine.topic.desc}],
    'topicShared': mine?.sharedTeams ?? 0,
    'teamWith': [for (final st in (mine?.team ?? const <Student>[])) if (st.id != studentId) st.fullName],
    // One file per team: the team's first member uploads it, the rest read it.
    'uploadReg': mine == null ? '' : mine.team.first.regNo,
    'uploadByName':
        mine != null && mine.team.first.id != studentId ? mine.team.first.fullName : '',
    'notified': r.notified,
    'title': r.title,
    'due': r.due,
    'status': r.status.name,
    'mark': r.mark,
    if (r.scores.any((e) => e != null) && !r.scores.any((e) => e != null && e != 0 && e != 1))
      'rubric': [
        for (var i = 0; i < r.scores.length && i < s.course.rubric.length; i++)
          {'t': s.course.rubric[i].title, 's': r.scores[i]}
      ],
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

  /// Publishes one student's record only (no catalog write).
  Future<void> syncStudent(Snapshot s, Student st);

  /// Reads the student's record back from the server and tells whether it
  /// carries [title] (or no research when [title] is empty).
  Future<bool> verifyPublished(String code, String regKey, String title) async => true;

  /// Reads the student's record back from the server and tells whether it
  /// carries the teacher profile [name] (empty means no profile).
  Future<bool> verifyProfile(String code, String regKey, String name, String title, String bio) async => true;

  /// Creates a fresh portal code and moves the portal to it.
  Future<String> regeneratePortalCode(Snapshot s);

  /// Gives the module its internal key if it has none yet. The code is never
  /// shown or typed: it only names the portal document, so publishing works
  /// with nothing to set up.
  Future<String> ensurePortalCode(Snapshot s);

  /// Removes the account binding of one registration number so the real
  /// student can claim it again.
  Future<void> resetClaim(String code, String regNo);

  /// Removes the portal record and the claim left under a registration key
  /// the student no longer uses.
  Future<void> dropRecord(String code, String regKey);

  /// Students waiting for the teacher's approval on this module.
  Future<List<JoinRequest>> listRequests(String code);
  /// The students who hold a claim on this module but have no record in the
  /// teacher's list: he never added them, they joined with the code.
  Future<List<Joiner>> listJoiners(String code);

  /// Teacher: every student who holds a claim on this module becomes a row in
  /// his own list, once, with the name and group from his record. Joining is
  /// enough — the teacher never has to accept anyone. Returns how many rows
  /// were added.
  Future<int> adoptJoinedStudents(Course c);

  /// Every row of the module's public list, as the code-joiners see it. The
  /// teacher's screen uses it to show a student who joined with the code and
  /// is not on his own roster yet, with empty marks.
  Future<List<Student>> listPortalRecords(String code);

  /// Approves a request: binds the student's account to his record.
  Future<void> approveRequest(String code, JoinRequest r);

  /// Rejects (deletes) a request. The student may ask again.
  Future<void> rejectRequest(String code, String uid);

  /// Student-card photos waiting for this reviewer.
  Future<List<PendingVerification>> listVerifications();

  /// Accepts or rejects one card. Accepting marks the student verified; the
  /// photo is deleted either way. [reason] is shown to the student on reject.
  Future<void> reviewVerification(String uid, {required bool approve, String reason = ''});

  /// Teacher sign-ups waiting for the manager's approval.
  Future<List<PendingTeacher>> listPendingTeachers();

  /// Decides a teacher sign-up. Approving opens his teacher area; rejecting
  /// removes his profile, so the mailbox carries no role and cannot reach the
  /// teacher area again.
  Future<void> decideTeacher(String uid, {required bool approve});

  /// Modules this teacher runs (first one is the original, id "main").
  String get activeModule;
  Future<List<ModuleInfo>> listModules();
  Future<void> switchModule(String id);

  /// Creates a module and makes it the current one. Returns its id.
  Future<String> addModule({required String name, required String specialty, required String level});

  /// The module names a teacher may pick from when he adds a module: the names
  /// already registered in the platform, each marked [ModuleName.taken] when
  /// another teacher holds it for the same specialty and level. Empty when the
  /// list cannot be read, and the sheet then falls back to typing the name.
  Future<List<ModuleName>> moduleNames({String specialty = '', String level = ''}) async => const [];

  /// The groups this module carries, from the same place the «أفواج» screen
  /// writes them. The exam form reads this together with the roster's own
  /// group column, so a group he chose shows up wherever it was entered.
  Future<List<String>> moduleGroups() async => const [];

  /// Deletes a module: its course document, its catalog entry and its portal
  /// with everything published under it. Refused when the module still has
  /// students, because their records live under it.
  Future<void> deleteModule(String id);
}

/// In-memory store used by tests and screenshot renders.
class MemoryStore implements DataStore {
  final Map<String, Snapshot> _mods = {};
  String _active = 'main';
  final _c = StreamController<Snapshot>.broadcast();
  int _n = 0;
  int portalWrites = 0;

  Snapshot get _s => _mods[_active] ?? const Snapshot();
  set _s(Snapshot v) => _mods[_active] = v;

  /// Groups chosen on «أفواج» for this module, independent of the roster.
  List<String> chosenGroups;

  MemoryStore([Snapshot? initial, this.chosenGroups = const []]) {
    _mods['main'] = initial ?? const Snapshot();
  }

  /// A store with no module at all: what a new teacher's account holds before
  /// he adds his first module. The app shows the empty «مقاييسي» and the add
  /// button, and nothing is created behind his back.
  MemoryStore.empty() : chosenGroups = const [] {
    _active = '';
  }

  @override
  String get activeModule => _active;

  @override
  Future<List<ModuleInfo>> listModules() async => [
        for (final e in _mods.entries)
          ModuleInfo(
              id: e.key,
              name: e.value.course.name,
              specialty: e.value.course.specialty,
              level: e.value.course.level,
              code: e.value.course.portalCode,
              students: e.value.students.length)
      ];

  @override
  Future<void> switchModule(String id) async {
    if (!_mods.containsKey(id)) return;
    _active = id;
    _c.add(_s);
  }

  @override
  @override
  Future<void> deleteModule(String id) async {
    if (_mods.length <= 1) {
      // The last module goes and nothing is put back in its place: an account
      // with no module is the state a new account starts in, and the screen
      // offers the add button there.
      _mods.clear();
      _active = '';
      _c.add(const Snapshot());
      return;
    }
    _mods.remove(id);
    if (_active == id) _active = _mods.keys.first;
    _c.add(_s);
  }

  @override
  Future<String> addModule({required String name, required String specialty, required String level}) async {
    final id = 'mod${_mods.length}';
    _mods[id] = Snapshot(course: Course(name: name, specialty: specialty, level: level));
    _active = id;
    _c.add(_s);
    return id;
  }

  @override
  Future<List<ModuleName>> moduleNames({String specialty = '', String level = ''}) async => [
        for (final e in _mods.entries)
          ModuleName(e.value.course.name,
              taken: e.value.course.name.isNotEmpty && e.key != _active)
      ];

  @override
  Future<List<String>> moduleGroups() async {
    final keys = <String, String>{};
    for (final g in chosenGroups) {
      final t = g.trim();
      if (t.isNotEmpty) keys.putIfAbsent(Student.groupKey(t), () => t);
    }
    for (final s in _s.students) {
      final t = s.group.trim();
      if (t.isNotEmpty) keys.putIfAbsent(Student.groupKey(t), () => t);
    }
    return keys.values.toList()..sort();
  }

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
    final list = [..._s.sessions, Session(id: _id(), number: s.number, date: s.date, groups: s.groups)];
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

  @override
  Future<String> ensurePortalCode(Snapshot s) async =>
      s.course.portalCode.isEmpty ? 'testportal' : s.course.portalCode;

  final List<Student> synced = [];
  @override
  Future<void> syncStudent(Snapshot s, Student st) async => synced.add(st);
  @override
  Future<bool> verifyProfile(String code, String regKey, String name, String title, String bio) async => true;
  @override
  Future<bool> verifyPublished(String code, String regKey, String title) async => true;

  final List<JoinRequest> requests = [];
  final List<String> approved = [];
  @override
  Future<List<JoinRequest>> listRequests(String code) async => List.of(requests);
  @override
  Future<List<Joiner>> listJoiners(String code) async => const [];
  @override
  Future<int> adoptJoinedStudents(Course c) async => 0;
  @override
  Future<List<Student>> listPortalRecords(String code) async => const [];
  @override
  Future<void> approveRequest(String code, JoinRequest r) async {
    approved.add(r.bac);
    requests.removeWhere((e) => e.uid == r.uid);
  }

  @override
  Future<void> rejectRequest(String code, String uid) async => requests.removeWhere((e) => e.uid == uid);

  final List<PendingVerification> verifications = [];
  final List<String> reviewed = [];
  @override
  Future<List<PendingVerification>> listVerifications() async => List.of(verifications);
  @override
  Future<void> reviewVerification(String uid, {required bool approve, String reason = ''}) async {
    reviewed.add('$uid:${approve ? 'ok' : 'no'}:$reason');
    verifications.removeWhere((e) => e.uid == uid);
  }

  final List<PendingTeacher> pendingTeachers = [];
  final List<String> teacherDecisions = [];
  @override
  Future<List<PendingTeacher>> listPendingTeachers() async => List.of(pendingTeachers);
  @override
  Future<void> decideTeacher(String teacherUid, {required bool approve}) async {
    teacherDecisions.add('$teacherUid:${approve ? 'ok' : 'no'}');
    pendingTeachers.removeWhere((e) => e.uid == teacherUid);
  }

  final List<String> claimResets = [];
  @override
  Future<void> resetClaim(String code, String regNo) async => claimResets.add(Student.regKeyOf(regNo));

  @override
  Future<void> dropRecord(String code, String regKey) async {}

  @override
  Future<String> regeneratePortalCode(Snapshot s) async {
    final code = newPortalCode();
    await saveCourse(s.course.copyWith(portalCode: code));
    return code;
  }
}

/// Firestore-backed store. Layout:
/// users/{uid}/private/course (first module) or course_{mid} (others),
/// users/{uid}/private/modules (list and current module),
/// users/{uid}/students|sessions|attendance|grades/{id} (students and sessions
/// carry a "mid" field; a missing one means the first module "main"),
/// portals/{code}, portals/{code}/records/{regKey}, catalog/{code}
class FirestoreStore implements DataStore {
  final String uid;
  final FirebaseFirestore db;

  FirestoreStore(this.uid, {FirebaseFirestore? firestore})
      : db = firestore ?? FirebaseFirestore.instance;

  String _active = 'main';
  List<String> _ids = ['main'];
  Future<void>? _loaded;
  final _switches = StreamController<void>.broadcast();

  DocumentReference<Map<String, dynamic>> get _root => db.collection('users').doc(uid);
  CollectionReference<Map<String, dynamic>> _col(String n) => _root.collection(n);
  DocumentReference<Map<String, dynamic>> _courseDocOf(String id) =>
      _col('private').doc(id == 'main' ? 'course' : 'course_$id');
  DocumentReference<Map<String, dynamic>> get _courseDoc => _courseDocOf(_active);
  DocumentReference<Map<String, dynamic>> get _registry => _col('private').doc('modules');

  Future<void> _ensureLoaded() => _loaded ??= _loadRegistry();

  Future<void> _loadRegistry() async {
    try {
      final d = await _registry.get();
      if (d.exists) {
        final ids = ((d.data()?['ids'] as List?) ?? const []).map((e) => e.toString()).toList();
        if (ids.isNotEmpty) _ids = ids;
        final a = (d.data()?['active'] ?? 'main').toString();
        _active = _ids.contains(a) ? a : _ids.first;
      }
    } catch (_) {
      _loaded = null; // retry next time
      rethrow;
    }
  }

  Future<void> _saveRegistry() => _registry.set({'ids': _ids, 'active': _active});

  bool _inModule(Map<String, dynamic> d) => (d['mid'] ?? 'main').toString() == _active;

  @override
  String get activeModule => _active;

  @override
  Future<List<ModuleInfo>> listModules() async {
    await _ensureLoaded();
    final counts = <String, int>{};
    for (final d in (await _col('students').get()).docs) {
      final m = (d.data()['mid'] ?? 'main').toString();
      counts[m] = (counts[m] ?? 0) + 1;
    }
    final out = <ModuleInfo>[];
    for (final id in _ids) {
      final c = await _courseDocOf(id).get();
      final course = c.exists ? Course.fromMap(c.data()!) : const Course();
      out.add(ModuleInfo(id: id, name: course.name, specialty: course.specialty, level: course.level, code: course.portalCode, students: counts[id] ?? 0));
    }
    return out;
  }

  @override
  Future<void> switchModule(String id) async {
    await _ensureLoaded();
    if (!_ids.contains(id) || id == _active) return;
    _active = id;
    await _saveRegistry();
    _switches.add(null);
  }

  @override
  Future<String> addModule({required String name, required String specialty, required String level}) async {
    await _ensureLoaded();
    final id = 'm${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}';
    await _courseDocOf(id).set(Course(name: name, specialty: specialty, level: level).toMap());
    _ids = [..._ids, id];
    _active = id;
    await _saveRegistry();
    _switches.add(null);
    return id;
  }

  /// The Firestore build keeps no platform-wide module list; the sheet falls
  /// back to typing a name, which is what it always did there.
  @override
  Future<List<ModuleName>> moduleNames({String specialty = '', String level = ''}) async => const [];

  /// The Firestore build has no module_groups table: the roster's own group
  /// column is the only source there, and the exam form reads it directly.
  @override
  Future<List<String>> moduleGroups() async => const [];

  @override
  Future<void> deleteModule(String id) async {
    await _ensureLoaded();
    // A module that still has students is never deleted: their attendance,
    // grades and research live under it. The screen says so before calling.
    for (final d in (await _col('students').get()).docs) {
      if ((d.data()['mid'] ?? 'main').toString() == id) throw StateError('has-students');
    }
    final snap = await _courseDocOf(id).get();
    final code = ((snap.data()?['portalCode']) ?? '').toString();
    if (code.isNotEmpty) {
      try {
        await db.collection('catalog').doc(code).delete();
      } catch (_) {}
      try {
        final p = _portal(code);
        for (final sub in ['records', 'claims', 'requests']) {
          for (final d in (await p.collection(sub).get()).docs) {
            await d.reference.delete();
          }
        }
        await p.delete();
      } catch (_) {}
    }
    await _courseDocOf(id).delete();
    _ids = [..._ids]..remove(id);
    if (_ids.isEmpty) _ids = ['main'];
    if (_active == id) _active = _ids.first;
    await _saveRegistry();
    _switches.add(null);
  }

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
    StreamSubscription? sw;
    var gen = 0;
    var course = const Course();
    var students = <Student>[];
    var sessions = <Session>[];
    var attendance = <String, Map<String, AttStatus>>{};
    var grades = <String, ManualGrades>{};
    final ready = <String>{};

    void emit(int g, String part) {
      if (g != gen) return;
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

    Future<void> stop() async {
      gen++;
      for (final s in subs) {
        await s.cancel();
      }
      subs.clear();
      ready.clear();
    }

    Future<void> start() async {
      try {
        await _ensureLoaded();
      } catch (e) {
        if (!ctl.isClosed) ctl.addError(e);
        return;
      }
      if (ctl.isClosed) return;
      final g = ++gen;
      subs.add(_courseDoc.snapshots().listen((d) {
        course = d.exists ? Course.fromMap(d.data()!) : const Course();
        emit(g, 'course');
      }, onError: ctl.addError));
      subs.add(_col('students').snapshots().listen((q) {
        students = q.docs.where((d) => _inModule(d.data())).map((d) => Student.fromMap(d.id, d.data())).toList()
          ..sort((a, b) => a.regNo.compareTo(b.regNo));
        emit(g, 'students');
      }, onError: ctl.addError));
      subs.add(_col('sessions').snapshots().listen((q) {
        sessions = q.docs.where((d) => _inModule(d.data())).map((d) => Session.fromMap(d.id, d.data())).toList()
          ..sort((a, b) => a.number.compareTo(b.number));
        emit(g, 'sessions');
      }, onError: ctl.addError));
      subs.add(_col('attendance').snapshots().listen((q) {
        attendance = {
          for (final d in q.docs)
            d.id: {
              for (final e in Map<String, dynamic>.from(d.data()['s'] ?? {}).entries)
                e.key: AttStatusX.parse(e.value as String?)
            }
        };
        emit(g, 'attendance');
      }, onError: ctl.addError));
      subs.add(_col('grades').snapshots().listen((q) {
        grades = {for (final d in q.docs) d.id: ManualGrades.fromMap(d.data())};
        emit(g, 'grades');
      }, onError: ctl.addError));
    }

    ctl = StreamController<Snapshot>(
      onListen: () {
        sw = _switches.stream.listen((_) async {
          await stop();
          await start();
        });
        start();
      },
      onCancel: () async {
        await sw?.cancel();
        await stop();
      },
    );
    return ctl.stream;
  }

  @override
  Future<void> saveCourse(Course c) => _courseDoc.set(c.toMap());

  /// One line of history for a change the teacher just made. Firestore has no
  /// triggers, so the app writes it here. It never blocks the change.
  void _log(String table, String action, String target, {String detail = ''}) {
    final mid = _active;
    // The history is filed under the module's portal code when it has one, so
    // the screen that reads it by code finds it. Reading the course document is
    // cheap and happens after the change, never before it.
    () async {
      var code = '';
      try {
        final d = await _courseDoc.get(const GetOptions(source: Source.server));
        code = (d.data()?['portalCode'] ?? '').toString().trim();
      } catch (_) {
        code = '';
      }
      await writeLog(code.isEmpty ? mid : code, table, action, target, detail: detail);
    }();
  }

  @override
  Future<void> saveStudent(Student s) {
    final ref = s.id.isEmpty ? _col('students').doc() : _col('students').doc(s.id);
    _log('students', s.id.isEmpty ? 'add' : 'edit', s.fullName, detail: s.regNo);
    return ref.set({...s.toMap(), 'mid': _active});
  }

  Future<List<String>> _moduleStudentIds() async {
    final q = await _col('students').get();
    return [for (final d in q.docs) if (_inModule(d.data())) d.id];
  }

  Future<void> _deleteIds(String col, List<String> ids) async {
    for (var i = 0; i < ids.length; i += 400) {
      final b = db.batch();
      for (final id in ids.skip(i).take(400)) {
        b.delete(_col(col).doc(id));
      }
      await b.commit();
    }
  }

  @override
  Future<void> deleteStudent(String id) async {
    final b = db.batch();
    // Read his number before the batch lands, so his public side can go too.
    final local = (await _col('students').doc(id).get()).data();
    final reg = ((local?['regNo'] ?? id)).toString();
    final code = ((await _courseDoc.get()).data()?['portalCode'] ?? '').toString();
    b.delete(_col('students').doc(id));
    b.delete(_col('attendance').doc(id));
    b.delete(_col('grades').doc(id));
    // A student who joined with the code has no other trace on the list: his
    // claim and the row the join wrote go with him, or he would still show as
    // joined in the module after the teacher removed him.
    if (code.isNotEmpty && reg.isNotEmpty) {
      b.delete(_portal(code).collection('claims').doc(Student.regKeyOf(reg)));
      b.delete(_portal(code).collection('records').doc(Student.regKeyOf(reg)));
    }
    await b.commit();
  }

  @override
  Future<void> replaceStudents(List<Student> list, {required bool replace}) async {
    if (replace) {
      final ids = await _moduleStudentIds();
      await _deleteIds('students', ids);
      await _deleteIds('attendance', ids);
      await _deleteIds('grades', ids);
    }
    final existing = replace
        ? <String, String>{}
        : {
            for (final d in (await _col('students').get()).docs)
              if (_inModule(d.data())) (d.data()['regNo'] ?? '').toString(): d.id
          };
    for (var i = 0; i < list.length; i += 400) {
      final b = db.batch();
      for (final st in list.skip(i).take(400)) {
        final id = existing[st.regNo];
        final ref = id != null ? _col('students').doc(id) : _col('students').doc();
        b.set(ref, {...st.toMap(), 'mid': _active});
      }
      await b.commit();
    }
  }

  @override
  Future<void> addSession(Session s) {
    _log('sessions', 'add', '${s.number}');
    return _col('sessions').doc().set({...s.toMap(), 'mid': _active});
  }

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
    _log('attendance', 'present', sessionId, detail: '${studentIds.length}');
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
  Future<void> saveGrades(String studentId, ManualGrades g) {
    _log('grades', 'set', studentId);
    return _col('grades').doc(studentId).set(g.toMap());
  }

  @override
  Future<void> clearRecords() async {
    final sq = await _col('sessions').get();
    await _deleteIds('sessions', [for (final d in sq.docs) if (_inModule(d.data())) d.id]);
    final ids = await _moduleStudentIds();
    await _deleteIds('attendance', ids);
    await _deleteIds('grades', ids);
  }

  DocumentReference<Map<String, dynamic>> _portal(String code) =>
      db.collection('portals').doc(code);

  @override
  Future<String> ensurePortalCode(Snapshot s) async {
    final current = s.course.portalCode;
    if (current.isNotEmpty) return current;
    final code = newPortalCode();
    await saveCourse(s.course.copyWith(portalCode: code));
    return code;
  }

  @override
  Future<int> syncPortal(Snapshot s) async {
    final code = await ensurePortalCode(s);
    await _portal(code).set({
      'ownerUid': uid,
      'courseName': s.course.name,
      'announcements': s.course.announcements.map((a) => a.toMap()).toList(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    // Publishing does not wait for the students list. A module with its name,
    // specialty and year is listed at once (its internal key is created on the
    // first publish), and students of that specialty and year join it
    // themselves; the groups are only a hint, so an empty list is fine.
    // The groups he picked for this module win. The roster is only a fallback
    // for a module that has no assignment yet, so a build from before the
    // assignment existed keeps publishing exactly as it did.
    var picked = <String>[];
    try {
      final d = await db
          .collection('assignments')
          .doc(Assignment.idOf(code, yearKeyOf(s.course.level), uid))
          .get();
      picked = ((d.data()?['groups'] as List?) ?? const []).map((e) => e.toString()).toList();
    } catch (_) {}
    final groups = catalogGroupsFor(
      picked: picked,
      rosterGroups: s.students.map((st) => st.group),
    );
    if (s.course.name != 'اسم المقياس' && s.course.specialty.isNotEmpty && s.course.level.isNotEmpty) {
      await db.collection('catalog').doc(code).set({
        'module': s.course.name,
        'specialty': s.course.specialty,
        'year': s.course.level,
        'groups': groups,
        'code': code,
        'ownerUid': uid,
        // Where it sits in the university tree. Empty when he has not linked it
        // yet: the text above still decides then, exactly as before.
        'facultyId': s.course.facultyId,
        'departmentId': s.course.departmentId,
        'specialtyId': s.course.specialtyId,
      });
      // Older builds listed one entry per teacher under his uid. Move it.
      try {
        final legacy = await db.collection('catalog').doc(uid).get();
        if (legacy.exists && (legacy.data()?['code'] ?? '') == code) {
          await db.collection('catalog').doc(uid).delete();
        }
      } catch (_) {}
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
  Future<void> syncStudent(Snapshot s, Student st) =>
      _portal(s.course.portalCode).collection('records').doc(st.regKey).set(portalRecord(s, st));

  @override
  Future<bool> verifyProfile(String code, String regKey, String name, String title, String bio) async {
    final d = await _portal(code).collection('records').doc(regKey).get(const GetOptions(source: Source.server));
    final p = d.data()?['prof'];
    final gn = p is Map ? (p['name'] ?? '').toString() : '';
    final gt = p is Map ? (p['title'] ?? '').toString() : '';
    final gb = p is Map ? (p['bio'] ?? '').toString() : '';
    return gn == name && gt == title && gb == bio;
  }

  @override
  Future<bool> verifyPublished(String code, String regKey, String title) async {
    final d = await _portal(code).collection('records').doc(regKey).get(const GetOptions(source: Source.server));
    final info = d.data()?['researchInfo'];
    final got = info is Map ? (info['title'] ?? '').toString() : '';
    return got == title;
  }

  @override
  Future<List<PendingVerification>> listVerifications() async {
    final q = await db.collection('verifications').where('status', isEqualTo: 'pending').get();
    return [
      for (final d in q.docs)
        PendingVerification(
          uid: d.id,
          name: (d.data()['name'] ?? '').toString(),
          specialty: (d.data()['specialty'] ?? '').toString(),
          year: (d.data()['year'] ?? '').toString(),
          group: (d.data()['group'] ?? '').toString(),
          imageB64: (d.data()['img'] ?? '').toString(),
          regNo: await _regNoOf(d.id),
        )
    ];
  }

  /// The card document has no registration number; the student's account does.
  /// One read per pending card, and an empty string if it cannot be read.
  Future<String> _regNoOf(String studentUid) async {
    try {
      final a = await db.collection('accounts').doc(studentUid).get();
      return (a.data()?['bac'] ?? '').toString();
    } on FirebaseException {
      return '';
    }
  }

  @override
  Future<void> reviewVerification(String studentUid, {required bool approve, String reason = ''}) async {
    final b = db.batch();
    final at = FieldValue.serverTimestamp();
    b.update(db.collection('verifications').doc(studentUid), {
      'status': approve ? 'verified' : 'rejected',
      'reason': approve ? '' : (reason.length > 140 ? reason.substring(0, 140) : reason),
      'reviewedBy': uid,
      'reviewedAt': at,
      'img': '',
    });
    if (approve) {
      b.update(db.collection('accounts').doc(studentUid), {'verified': true, 'verifiedBy': uid, 'verifiedAt': at});
    }
    await b.commit();
  }

  /// Teacher sign-ups: a teacher profile is written with approved:false, and
  /// nothing else in the platform carries that field, so one query finds them.
  @override
  Future<List<PendingTeacher>> listPendingTeachers() async {
    final q = await db.collection('accounts').where('approved', isEqualTo: false).get();
    final out = <PendingTeacher>[];
    for (final d in q.docs) {
      final m = d.data();
      if ((m['role'] ?? '').toString() != 'teacher') continue;
      final name = '${m['first'] ?? ''} ${m['last'] ?? ''}'.trim();
      out.add(PendingTeacher(uid: d.id, name: name, email: (m['email'] ?? '').toString()));
    }
    out.sort((a, b) => a.name.compareTo(b.name));
    return out;
  }

  @override
  Future<void> decideTeacher(String teacherUid, {required bool approve}) async {
    final ref = db.collection('accounts').doc(teacherUid);
    if (!approve) {
      await ref.delete();
      return;
    }
    await ref.update({
      'approved': true,
      'approvedBy': uid,
      'approvedAt': FieldValue.serverTimestamp(),
    });
  }

  @override
  Future<List<Student>> listPortalRecords(String code) async {
    if (code.isEmpty) return const [];
    try {
      final q = await _portal(code).collection('records').get();
      return [
        for (final d in q.docs)
          Student(
            id: d.id,
            regNo: (d.data()['regNo'] ?? d.id).toString(),
            firstName: (d.data()['firstName'] ?? '').toString(),
            lastName: (d.data()['lastName'] ?? '').toString(),
            group: (d.data()['group'] ?? '').toString(),
          )
      ];
    } on FirebaseException {
      return const [];
    }
  }

  @override
  Future<void> resetClaim(String code, String regNo) =>
      _portal(code).collection('claims').doc(Student.regKeyOf(regNo)).delete();

  @override
  Future<void> dropRecord(String code, String regKey) async {
    if (code.isEmpty || regKey.isEmpty) return;
    await _portal(code).collection('records').doc(regKey).delete();
    await _portal(code).collection('claims').doc(regKey).delete();
  }

  @override
  Future<int> adoptJoinedStudents(Course c) async {
    if (c.portalCode.isEmpty) return 0;
    final portal = db.collection('portals').doc(c.portalCode);
    final claims = await portal.collection('claims').get();
    if (claims.docs.isEmpty) return 0;
    final roster = await _col('students').get();
    final have = <String>{
      for (final d in roster.docs) Student.regKeyOf((d.data()['regNo'] ?? '').toString()),
    };
    var added = 0;
    for (final cl in claims.docs) {
      final reg = Student.regKeyOf(cl.id);
      if (reg.isEmpty || have.contains(reg)) continue;
      var first = '';
      var last = '';
      var group = '';
      try {
        final rec = await portal.collection('records').doc(cl.id).get();
        final d = rec.data() ?? const <String, dynamic>{};
        first = (d['firstName'] ?? '').toString().trim();
        last = (d['lastName'] ?? '').toString().trim();
        group = (d['group'] ?? '').toString().trim();
      } on FirebaseException catch (e) {
        if (e.code != 'permission-denied') rethrow;
      }
      final name = (cl.data()['name'] ?? '').toString();
      final st = studentFromJoiner(Joiner(reg: cl.id, name: first.isEmpty && last.isEmpty ? name : '$first $last'),
          group: group, specialty: c.specialty, year: c.level);
      try {
        await _col('students').doc().set({...st.toMap(), 'mid': _active});
        have.add(reg);
        added++;
      } catch (_) {
        // one failed row must not stop the rest
      }
    }
    return added;
  }

  Future<List<Joiner>> listJoiners(String code) async {
    final p = _portal(code);
    final claims = await p.collection('claims').get();
    final out = <Joiner>[];
    for (final d in claims.docs) {
      final rec = await p.collection('records').doc(d.id).get();
      if (rec.exists) continue;
      out.add(Joiner(reg: d.id, name: (d.data()['name'] ?? '').toString(), uid: (d.data()['uid'] ?? '').toString()));
    }
    out.sort((a, b) => a.name.compareTo(b.name));
    return out;
  }

  @override
  Future<List<JoinRequest>> listRequests(String code) async {
    final q = await _portal(code).collection('requests').get();
    return [
      for (final d in q.docs)
        JoinRequest(
          uid: d.id,
          bac: (d.data()['bac'] ?? '').toString(),
          name: (d.data()['name'] ?? '').toString(),
          group: (d.data()['group'] ?? '').toString(),
          first: (d.data()['first'] ?? '').toString(),
          last: (d.data()['last'] ?? '').toString(),
          specialty: (d.data()['specialty'] ?? '').toString(),
          year: (d.data()['year'] ?? '').toString(),
        )
    ];
  }

  @override
  Future<void> approveRequest(String code, JoinRequest r) async {
    // The teacher's screen writes his roster row before this call, so nothing
    // here touches the record: a second write is what put his name twice on
    // the list and reset his marks to zero.
    final key = Student.regKeyOf(r.bac);
    await _portal(code).collection('claims').doc(key).set({'uid': r.uid, 'name': r.name});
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
      try {
        await db.collection('catalog').doc(old).delete();
      } catch (_) {}
      try {
        final legacy = await db.collection('catalog').doc(uid).get();
        if (legacy.exists && (legacy.data()?['code'] ?? '') == old) {
          await db.collection('catalog').doc(uid).delete();
        }
      } catch (_) {}
    }
    await saveCourse(s.course.copyWith(portalCode: code));
    return code;
  }
}
