import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide Session, Snapshot;

import '../assignments.dart';
import '../models.dart';
import '../store.dart';

/// The teacher's data, on PostgreSQL through Supabase.
///
/// Same [DataStore] contract as the Firestore one, so no screen changes: a
/// module is a row, its roster, sessions, marks and portal records hang off it,
/// and the active module is a column on the profile. Every write refreshes the
/// snapshot, and a timer re-reads it so a change made elsewhere still lands.
class SupabaseStore implements DataStore {
  SupabaseStore(this.uid, {SupabaseClient? client})
      : sb = client ?? Supabase.instance.client;

  final SupabaseClient sb;
  final String uid;

  String _active = '';
  Future<void>? _loaded;
  final _out = StreamController<Snapshot>.broadcast();
  int _listeners = 0;

  @override
  String get activeModule => _active;

  // ------------------------------------------------------------ plumbing

  Future<void> _ensureLoaded() => _loaded ??= _load();

  Future<void> _load() async {
    try {
      final p = await sb
          .from('profiles')
          .select('active_module_id')
          .eq('id', uid)
          .maybeSingle();
      var id = (p?['active_module_id'] ?? '').toString();
      final mods = await sb
          .from('modules')
          .select('id')
          .eq('teacher_id', uid)
          .order('created_at');
      final ids = [for (final m in mods) m['id'].toString()];
      if (ids.isEmpty) {
        // A new teacher starts with nothing. No module is created here: he
        // sees the empty «مقاييسي» with the add button and chooses his own
        // module, so the account never carries a module he did not make.
        _active = '';
        await sb.from('profiles').update({'active_module_id': null}).eq('id', uid);
        return;
      } else if (!ids.contains(id)) {
        id = ids.first;
      }
      _active = id;
      await sb.from('profiles').update({'active_module_id': id}).eq('id', uid);
    } catch (_) {
      _loaded = null;
      rethrow;
    }
  }

  /// A write that hangs off a module refuses to run when the account has no
  /// module yet: there is nothing to attach it to, and an empty uuid is not a
  /// module id.
  void _requireModule() {
    if (_active.isEmpty) throw StateError('no-module');
  }

  static List<String> _strList(Object? v) =>
      [for (final e in (v as List? ?? const [])) e.toString()];

  static List<Map<String, dynamic>> _mapList(Object? v) => [
        for (final e in (v as List? ?? const []))
          if (e is Map) Map<String, dynamic>.from(e)
      ];

  static DateTime? _time(Object? v) =>
      v == null ? null : DateTime.tryParse(v.toString())?.toLocal();

  // ------------------------------------------------------------ reading

  Future<Snapshot> _fetch() async {
    await _ensureLoaded();
    final mid = _active;
    // No module yet: an empty snapshot, not a query with an empty uuid.
    if (mid.isEmpty) return const Snapshot();
    final mod = await sb.from('modules').select().eq('id', mid).maybeSingle();
    final anns = await sb
        .from('announcements')
        .select('title, body, at')
        .eq('module_id', mid)
        .order('at');
    final stu = await sb.from('students').select().eq('module_id', mid).order('reg_no');
    final ses = await sb.from('sessions').select().eq('module_id', mid).order('number');

    final sids = [for (final s in ses) s['id'].toString()];
    final pids = [for (final s in stu) s['id'].toString()];
    final att = sids.isEmpty
        ? <Map<String, dynamic>>[]
        : await sb
            .from('attendance')
            .select('session_id, student_id, state')
            .inFilter('session_id', sids);
    final grd = pids.isEmpty
        ? <Map<String, dynamic>>[]
        : await sb
            .from('grades')
            .select('student_id, research, exam1, exam2, participation')
            .inFilter('student_id', pids);

    final attendance = <String, Map<String, AttStatus>>{};
    for (final r in att) {
      attendance.putIfAbsent(r['student_id'].toString(), () => {})[
          r['session_id'].toString()] = AttStatusX.parse((r['state'] ?? '').toString());
    }
    return Snapshot(
      course: courseOf(mod ?? const {}, [
        for (final a in anns)
          Announcement((a['title'] ?? '').toString(), (a['body'] ?? '').toString())
      ]),
      students: [
        for (final s in stu)
          Student(
            id: s['id'].toString(),
            regNo: (s['reg_no'] ?? '').toString(),
            firstName: (s['first_name'] ?? '').toString(),
            lastName: (s['last_name'] ?? '').toString(),
            group: (s['group_name'] ?? '').toString(),
            specialty: (s['specialty'] ?? '').toString(),
            year: (s['year'] ?? '').toString(),
            email: (s['email'] ?? '').toString(),
            phone: (s['phone'] ?? '').toString(),
          )
      ],
      sessions: [
        for (final s in ses)
          Session(
            id: s['id'].toString(),
            number: (s['number'] as num?)?.toInt() ?? 0,
            date: (s['held_on'] ?? '').toString(),
            groups: _strList(s['groups']),
          )
      ],
      attendance: attendance,
      grades: {
        for (final g in grd)
          g['student_id'].toString(): ManualGrades(
            research: (g['research'] as num?)?.toDouble(),
            exam1: (g['exam1'] as num?)?.toDouble(),
            exam2: (g['exam2'] as num?)?.toDouble(),
            participation: (g['participation'] as num?)?.toDouble(),
          )
      },
    );
  }

  /// A module row as the app's Course.
  static Course courseOf(Map<String, dynamic> m, List<Announcement> anns) => Course(
        name: (m['name'] ?? 'اسم المقياس').toString(),
        level: (m['level'] ?? '').toString(),
        specialty: (m['specialty'] ?? '').toString(),
        semester: (m['semester'] ?? '').toString(),
        unit: (m['unit'] ?? '').toString(),
        hours: (m['hours'] ?? '').toString(),
        coef: (m['coef'] ?? '').toString(),
        credit: (m['credit'] ?? '').toString(),
        objectives: _strList(m['objectives']),
        axes: _strList(m['axes']),
        announcements: anns,
        researches: [for (final e in _mapList(m['researches'])) Research.fromMap(e)],
        topics: [for (final e in _mapList(m['topics'])) Topic.fromMap(e)],
        researchTitles: _strList(m['research_titles']),
        portalCode: (m['portal_code'] ?? '').toString(),
        facultyId: (m['faculty_id'] ?? '').toString(),
        departmentId: (m['department_id'] ?? '').toString(),
        specialtyId: (m['specialty_id'] ?? '').toString(),
        profName: (m['prof_name'] ?? '').toString(),
        profBio: (m['prof_bio'] ?? '').toString(),
        profTitle: (m['prof_title'] ?? '').toString(),
        rubric: (m['rubric'] as List?) == null ||
                (m['rubric'] as List).length != kDefaultRubric.length
            ? kDefaultRubric
            : [for (final e in _mapList(m['rubric'])) RubricItem.fromMap(e)],
      );

  Map<String, dynamic> _rowOf(Course c) => {
        'name': c.name,
        'level': c.level,
        'specialty': c.specialty,
        'semester': c.semester,
        'unit': c.unit,
        'hours': c.hours,
        'coef': c.coef,
        'credit': c.credit,
        'objectives': c.objectives,
        'axes': c.axes,
        'rubric': [for (final r in c.rubric) r.toMap()],
        'prof_name': c.profName,
        'prof_bio': c.profBio,
        'prof_title': c.profTitle,
        'faculty_id': c.facultyId,
        'department_id': c.departmentId,
        'specialty_id': c.specialtyId,
        'portal_code': c.portalCode.isEmpty ? null : c.portalCode,
        'researches': [for (final r in c.researches) r.toMap()],
        'topics': [for (final t in c.topics) t.toMap()],
        'research_titles': c.researchTitles,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      };

  // ------------------------------------------------------------ watching

  @override
  Stream<Snapshot> watch() {
    Timer? timer;
    Future<void> tick() async {
      try {
        final s = await _fetch();
        if (!_out.isClosed) _out.add(s);
        unawaited(_saveCache(s));
      } catch (e) {
        final cached = await _loadCache();
        if (cached != null) {
          if (!_out.isClosed) _out.add(cached);
        } else if (!_out.isClosed) {
          _out.addError(e);
        }
      }
    }

    _out.onListen = () {
      _listeners++;
      tick();
      timer = Timer.periodic(const Duration(seconds: 20), (_) => tick());
    };
    _out.onCancel = () {
      _listeners--;
      timer?.cancel();
    };
    return _out.stream;
  }

  /// Re-reads after a write, so the screen shows what the server now holds.
  Future<void> _poke() async {
    if (_listeners == 0) return;
    try {
      final s = await _fetch();
      if (!_out.isClosed) _out.add(s);
      unawaited(_saveCache(s));
    } catch (_) {}
  }

  Future<File?> _cacheFile() async {
    try {
      final dir = await getApplicationSupportDirectory();
      return File('${dir.path}/rafiq_${uid}_$_active.json');
    } catch (_) {
      return null;
    }
  }

  Future<void> _saveCache(Snapshot s) async {
    final f = await _cacheFile();
    if (f == null) return;
    try {
      await f.writeAsString(jsonEncode(s.toJson()));
    } catch (_) {}
  }

  Future<Snapshot?> _loadCache() async {
    final f = await _cacheFile();
    if (f == null) return null;
    try {
      if (!await f.exists()) return null;
      final m = jsonDecode(await f.readAsString());
      return m is Map ? Snapshot.fromJson(Map<String, dynamic>.from(m)) : null;
    } catch (_) {
      return null;
    }
  }

  // ------------------------------------------------------------ the module

  @override
  Future<List<ModuleInfo>> listModules() async {
    await _ensureLoaded();
    final mods = await sb.from('modules').select().eq('teacher_id', uid).order('created_at');
    final stu = await sb.from('students').select('module_id').eq('teacher_id', uid);
    final counts = <String, int>{};
    for (final s in stu) {
      final m = (s['module_id'] ?? '').toString();
      counts[m] = (counts[m] ?? 0) + 1;
    }
    return [
      for (final m in mods)
        ModuleInfo(
          id: m['id'].toString(),
          name: (m['name'] ?? '').toString(),
          specialty: (m['specialty'] ?? '').toString(),
          level: (m['level'] ?? '').toString(),
          code: (m['portal_code'] ?? '').toString(),
          students: counts[m['id'].toString()] ?? 0,
        )
    ];
  }

  @override
  Future<void> switchModule(String id) async {
    await _ensureLoaded();
    if (id.isEmpty || id == _active) return;
    final row = await sb
        .from('modules')
        .select('id')
        .eq('id', id)
        .eq('teacher_id', uid)
        .maybeSingle();
    if (row == null) return;
    _active = id;
    await sb.from('profiles').update({'active_module_id': id}).eq('id', uid);
    await _poke();
  }

  @override
  Future<String> addModule(
      {required String name, required String specialty, required String level}) async {
    await _ensureLoaded();
    try {
      final row = await sb
          .from('modules')
          .insert({'teacher_id': uid, 'name': name, 'specialty': specialty, 'level': level})
          .select('id')
          .single();
      final id = row['id'].toString();
      _active = id;
      await sb.from('profiles').update({'active_module_id': id}).eq('id', uid);
      await _poke();
      return id;
    } on PostgrestException catch (e) {
      // The database refuses a module another teacher already holds. That is a
      // rule, not a connection problem, and it is said in words.
      if (e.message.contains(moduleTakenMarker) || e.code == '23505') {
        throw StateError('module-taken');
      }
      rethrow;
    }
  }

  @override
  Future<List<String>> moduleGroups() async {
    await _ensureLoaded();
    if (_active.isEmpty) return const [];
    try {
      final rows = await sb
          .from('module_groups')
          .select('group_name')
          .eq('module_id', _active)
          .order('group_name');
      final out = <String>[];
      for (final r in rows) {
        final g = (r['group_name'] ?? '').toString().trim();
        if (g.isNotEmpty && !out.contains(g)) out.add(g);
      }
      return out;
    } catch (_) {
      // Unreadable list is not an error here: the roster's own group column is
      // still offered, and typing still works.
      return const [];
    }
  }

  /// The sentence the SQL trigger raises, and the sentence the sheet shows.
  static const moduleTakenMarker = 'HIS_MODULE_ALREADY_TAKEN';

  @override
  Future<List<ModuleName>> moduleNames({String specialty = '', String level = ''}) async {
    try {
      final rows = await sb.rpc('module_catalog', params: {
        'p_specialty': specialty,
        'p_level': level,
      });
      return [
        for (final r in (rows as List? ?? const []))
          if (r is Map && (r['name'] ?? '').toString().trim().isNotEmpty)
            ModuleName(
              r['name'].toString().trim(),
              taken: r['taken'] == true,
            )
      ];
    } catch (_) {
      // No list readable: the sheet lets him type the name, as before.
      return const [];
    }
  }

  @override
  Future<void> deleteModule(String id) async {
    await _ensureLoaded();
    final used = await sb.from('students').select('id').eq('module_id', id).limit(1);
    if (used.isNotEmpty) throw StateError('has-students');
    await sb.from('modules').delete().eq('id', id).eq('teacher_id', uid);
    if (_active == id) {
      final left = await sb
          .from('modules')
          .select('id')
          .eq('teacher_id', uid)
          .order('created_at')
          .limit(1);
      // Nothing left: an account with no module, which is where a new teacher
      // starts. No replacement row is created.
      _active = left.isEmpty ? '' : left.first['id'].toString();
      await sb.from('profiles').update({
        'active_module_id': _active.isEmpty ? null : _active
      }).eq('id', uid);
    }
    await _poke();
  }

  @override
  Future<void> saveCourse(Course c) async {
    await _ensureLoaded();
    _requireModule();
    await sb.from('modules').update(_rowOf(c)).eq('id', _active).eq('teacher_id', uid);
    await sb.from('announcements').delete().eq('module_id', _active);
    if (c.announcements.isNotEmpty) {
      await sb.from('announcements').insert([
        for (final a in c.announcements)
          {'module_id': _active, 'title': a.text, 'body': a.date}
      ]);
    }
    await _poke();
  }

  // ------------------------------------------------------------ the roster

  @override
  Future<void> saveStudent(Student s) async {
    await _ensureLoaded();
    _requireModule();
    final row = {
      'teacher_id': uid,
      'module_id': _active,
      'reg_no': s.regNo,
      'first_name': s.firstName,
      'last_name': s.lastName,
      'group_name': s.group,
      'specialty': s.specialty,
      'year': s.year,
      'email': s.email,
      'phone': s.phone,
    };
    if (s.id.isEmpty) {
      await sb.from('students').insert(row);
    } else {
      await sb.from('students').update(row).eq('id', s.id);
    }
    await _poke();
  }

  @override
  Future<void> deleteStudent(String id) async {
    await _ensureLoaded();
    final row = await sb.from('students').select('reg_no').eq('id', id).maybeSingle();
    await sb.from('students').delete().eq('id', id);
    final reg = (row?['reg_no'] ?? '').toString();
    if (reg.isNotEmpty) {
      await sb
          .from('portal_records')
          .delete()
          .eq('module_id', _active)
          .eq('reg_key', Student.regKeyOf(reg));
    }
    await _poke();
  }

  @override
  Future<void> replaceStudents(List<Student> list, {required bool replace}) async {
    await _ensureLoaded();
    _requireModule();
    if (replace) {
      await sb.from('students').delete().eq('module_id', _active);
    }
    final have = replace
        ? <String, String>{}
        : {
            for (final r in await sb
                .from('students')
                .select('id, reg_no')
                .eq('module_id', _active))
              (r['reg_no'] ?? '').toString(): r['id'].toString()
          };
    for (var i = 0; i < list.length; i += 200) {
      final fresh = <Map<String, dynamic>>[];
      for (final st in list.skip(i).take(200)) {
        final row = {
          'teacher_id': uid,
          'module_id': _active,
          'reg_no': st.regNo,
          'first_name': st.firstName,
          'last_name': st.lastName,
          'group_name': st.group,
          'specialty': st.specialty,
          'year': st.year,
          'email': st.email,
          'phone': st.phone,
        };
        final id = have[st.regNo];
        if (id == null) {
          fresh.add(row);
        } else {
          await sb.from('students').update(row).eq('id', id);
        }
      }
      if (fresh.isNotEmpty) await sb.from('students').insert(fresh);
    }
    await _poke();
  }

  // ------------------------------------------------------------ sessions

  @override
  Future<void> addSession(Session s) async {
    await _ensureLoaded();
    _requireModule();
    await sb.from('sessions').insert({
      'teacher_id': uid,
      'module_id': _active,
      'number': s.number,
      'held_on': s.date,
      'groups': s.groups,
    });
    await _poke();
  }

  @override
  Future<void> deleteSession(String id) async {
    await sb.from('sessions').delete().eq('id', id);
    await _poke();
  }

  @override
  Future<void> setAttendance(String studentId, String sessionId, AttStatus st) async {
    await sb.from('attendance').upsert(
      {'session_id': sessionId, 'student_id': studentId, 'state': st.name},
      onConflict: 'session_id,student_id',
    );
    await _poke();
  }

  @override
  Future<void> setAllPresent(String sessionId, List<String> studentIds) async {
    if (studentIds.isEmpty) return;
    await sb.from('attendance').upsert(
      [
        for (final id in studentIds)
          {'session_id': sessionId, 'student_id': id, 'state': AttStatus.present.name}
      ],
      onConflict: 'session_id,student_id',
    );
    await _poke();
  }

  @override
  Future<void> saveGrades(String studentId, ManualGrades g) async {
    await _ensureLoaded();
    await sb.from('grades').upsert({
      'student_id': studentId,
      'teacher_id': uid,
      'research': g.research,
      'exam1': g.exam1,
      'exam2': g.exam2,
      'participation': g.participation,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }, onConflict: 'student_id');
    await _poke();
  }

  @override
  Future<void> clearRecords() async {
    await _ensureLoaded();
    final ids = [
      for (final r in await sb.from('students').select('id').eq('module_id', _active))
        r['id'].toString()
    ];
    await sb.from('sessions').delete().eq('module_id', _active);
    if (ids.isNotEmpty) {
      await sb.from('attendance').delete().inFilter('student_id', ids);
      await sb.from('grades').delete().inFilter('student_id', ids);
    }
    await _poke();
  }

  // ------------------------------------------------------------ submissions

  @override
  Future<Map<String, Submission>> listSubmissions(String code) async {
    if (code.isEmpty) return {};
    final mid = await _moduleIdOf(code);
    if (mid.isEmpty) return {};
    final rows = await sb
        .from('submissions')
        .select('name, bytes, at, students(reg_no)')
        .eq('module_id', mid);
    final out = <String, Submission>{};
    for (final r in rows) {
      final st = r['students'];
      final reg = st is Map ? (st['reg_no'] ?? '').toString() : '';
      if (reg.isEmpty) continue;
      out[reg] = Submission(
        name: (r['name'] ?? '').toString(),
        bytes: (r['bytes'] as num?)?.toInt() ?? 0,
        at: _time(r['at']) ?? DateTime.fromMillisecondsSinceEpoch(0),
      );
    }
    return out;
  }

  Future<String> _moduleIdOf(String code) async {
    if (code.isEmpty) return '';
    final r = await sb.from('modules').select('id').eq('portal_code', code).maybeSingle();
    return (r?['id'] ?? '').toString();
  }

  // ------------------------------------------------------------ the portal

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
    await _ensureLoaded();
    final code = await ensurePortalCode(s);
    await sb.from('modules').update({
      ..._rowOf(s.course.copyWith(portalCode: code)),
      'published': true,
    }).eq('id', _active);

    var picked = <String>[];
    try {
      final a = await sb
          .from('assignments')
          .select('groups')
          .eq('module_id', _active)
          .limit(1);
      if (a.isNotEmpty) picked = _strList(a.first['groups']);
    } catch (_) {}
    final groups = catalogGroupsFor(
      picked: picked,
      rosterGroups: s.students.map((st) => st.group),
    );
    await sb.from('module_groups').delete().eq('module_id', _active);
    if (groups.isNotEmpty) {
      await sb.from('module_groups').insert([
        for (final g in groups) {'module_id': _active, 'group_name': g}
      ]);
    }

    final recs = <Map<String, dynamic>>[];
    for (final st in s.students) {
      if (st.regKey.isEmpty) continue;
      recs.add({
        'module_id': _active,
        'reg_key': st.regKey,
        'doc': portalRecord(s, st),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      });
    }
    for (var i = 0; i < recs.length; i += 100) {
      await sb
          .from('portal_records')
          .upsert(recs.skip(i).take(100).toList(), onConflict: 'module_id,reg_key');
    }
    await _poke();
    return recs.length;
  }

  @override
  Future<void> syncStudent(Snapshot s, Student st) async {
    await _ensureLoaded();
    if (st.regKey.isEmpty) return;
    await sb.from('portal_records').upsert({
      'module_id': _active,
      'reg_key': st.regKey,
      'doc': portalRecord(s, st),
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }, onConflict: 'module_id,reg_key');
  }

  Future<Map<String, dynamic>?> _record(String code, String regKey) async {
    final mid = await _moduleIdOf(code);
    if (mid.isEmpty || regKey.isEmpty) return null;
    final r = await sb
        .from('portal_records')
        .select('doc')
        .eq('module_id', mid)
        .eq('reg_key', regKey)
        .maybeSingle();
    final d = r?['doc'];
    return d is Map ? Map<String, dynamic>.from(d) : null;
  }

  @override
  Future<bool> verifyPublished(String code, String regKey, String title) async {
    final d = await _record(code, regKey);
    final info = d?['researchInfo'];
    final got = info is Map ? (info['title'] ?? '').toString() : '';
    return got == title;
  }

  @override
  Future<bool> verifyProfile(
      String code, String regKey, String name, String title, String bio) async {
    final d = await _record(code, regKey);
    final p = d?['prof'];
    final gn = p is Map ? (p['name'] ?? '').toString() : '';
    final gt = p is Map ? (p['title'] ?? '').toString() : '';
    final gb = p is Map ? (p['bio'] ?? '').toString() : '';
    return gn == name && gt == title && gb == bio;
  }

  @override
  Future<String> regeneratePortalCode(Snapshot s) async {
    final code = newPortalCode();
    await saveCourse(s.course.copyWith(portalCode: code));
    return code;
  }

  @override
  Future<void> resetClaim(String code, String regNo) async {
    final mid = await _moduleIdOf(code);
    if (mid.isEmpty) return;
    final key = Student.regKeyOf(regNo);
    await sb.from('join_requests').delete().eq('module_id', mid).eq('reg_no', key);
    final rows = await sb.from('students').select('id').eq('module_id', mid).eq('reg_no', regNo);
    for (final r in rows) {
      await sb.from('students').update({'profile_id': null}).eq('id', r['id'].toString());
    }
  }

  @override
  Future<void> dropRecord(String code, String regKey) async {
    final mid = await _moduleIdOf(code);
    if (mid.isEmpty || regKey.isEmpty) return;
    await sb.from('portal_records').delete().eq('module_id', mid).eq('reg_key', regKey);
  }

  @override
  Future<List<Student>> listPortalRecords(String code) async {
    final mid = await _moduleIdOf(code);
    if (mid.isEmpty) return const [];
    final rows = await sb
        .from('students')
        .select('id, reg_no, first_name, last_name, group_name')
        .eq('module_id', mid)
        .order('reg_no');
    return [
      for (final r in rows)
        Student(
          id: r['id'].toString(),
          regNo: (r['reg_no'] ?? '').toString(),
          firstName: (r['first_name'] ?? '').toString(),
          lastName: (r['last_name'] ?? '').toString(),
          group: (r['group_name'] ?? '').toString(),
        )
    ];
  }

  // ------------------------------------------------------------ requests

  @override
  Future<List<JoinRequest>> listRequests(String code) async {
    final mid = await _moduleIdOf(code);
    if (mid.isEmpty) return const [];
    final rows = await sb
        .from('join_requests')
        .select(
            'profile_id, reg_no, full_name, group_chosen, profiles(first_name, last_name, specialty, year)')
        .eq('module_id', mid)
        .eq('status', 'pending');
    return [
      for (final r in rows)
        JoinRequest(
          uid: r['profile_id'].toString(),
          bac: (r['reg_no'] ?? '').toString(),
          name: (r['full_name'] ?? '').toString(),
          group: (r['group_chosen'] ?? '').toString(),
          first: r['profiles'] is Map ? (r['profiles']['first_name'] ?? '').toString() : '',
          last: r['profiles'] is Map ? (r['profiles']['last_name'] ?? '').toString() : '',
          specialty: r['profiles'] is Map ? (r['profiles']['specialty'] ?? '').toString() : '',
          year: r['profiles'] is Map ? (r['profiles']['year'] ?? '').toString() : '',
        )
    ];
  }

  @override
  @override
  Future<int> adoptJoinedStudents(Course c) async => 0;

  Future<List<Joiner>> listJoiners(String code) async {
    final mid = await _moduleIdOf(code);
    if (mid.isEmpty) return const [];
    // Compared by the same key the roster uses, so «2023/356» and «2023 356»
    // are one student: an approved request whose number is already on the list
    // is not offered again as a second row.
    final roster = {
      for (final r in await sb.from('students').select('reg_no').eq('module_id', mid))
        Student.regKeyOf((r['reg_no'] ?? '').toString())
    };
    final rows = await sb
        .from('join_requests')
        .select('profile_id, reg_no, full_name')
        .eq('module_id', mid)
        .eq('status', 'approved');
    final out = <Joiner>[
      for (final r in rows)
        if (!roster.contains(Student.regKeyOf((r['reg_no'] ?? '').toString())))
          Joiner(
            reg: (r['reg_no'] ?? '').toString(),
            name: (r['full_name'] ?? '').toString(),
            uid: r['profile_id'].toString(),
          )
    ];
    out.sort((a, b) => a.name.compareTo(b.name));
    return out;
  }

  @override
  Future<void> approveRequest(String code, JoinRequest r) async {
    final mid = await _moduleIdOf(code);
    if (mid.isEmpty) return;
    // One call decides the request and lands the student on the roster row that
    // already carries his registration number, so a teacher who imported his
    // list first does not end up with the same student twice.
    try {
      await sb.rpc('rafiq_approve_join', params: {
        'p_module': mid,
        'p_profile': r.uid,
        'p_group': r.group,
      });
      return;
    } on PostgrestException catch (e) {
      // The function is not deployed yet: the plain approval still stands, and
      // the roster's own duplicate rule keeps the list honest.
      if (e.code != 'PGRST202' && !e.message.contains('rafiq_approve_join')) rethrow;
    }
    await sb.from('join_requests').update({
      'status': 'approved',
      'decided_at': DateTime.now().toUtc().toIso8601String(),
      'group_final': r.group,
    }).eq('module_id', mid).eq('profile_id', r.uid);
  }

  @override
  Future<void> rejectRequest(String code, String uid) async {
    final mid = await _moduleIdOf(code);
    if (mid.isEmpty) return;
    await sb.from('join_requests').update({
      'status': 'rejected',
      'decided_at': DateTime.now().toUtc().toIso8601String(),
    }).eq('module_id', mid).eq('profile_id', uid);
  }

  // ------------------------------------------------------------ reviews

  @override
  Future<List<PendingVerification>> listVerifications() async {
    final rows = await sb
        .from('verifications')
        .select('profile_id, name, specialty, year, group_name, img, profiles(bac)')
        .eq('status', 'pending');
    return [
      for (final r in rows)
        PendingVerification(
          uid: (r['profile_id'] ?? '').toString(),
          name: (r['name'] ?? '').toString(),
          specialty: (r['specialty'] ?? '').toString(),
          year: (r['year'] ?? '').toString(),
          group: (r['group_name'] ?? '').toString(),
          imageB64: (r['img'] ?? '').toString(),
          regNo: r['profiles'] is Map ? (r['profiles']['bac'] ?? '').toString() : '',
        )
    ];
  }

  @override
  Future<void> reviewVerification(String studentUid,
      {required bool approve, String reason = ''}) async {
    // One call: the card and the person's verified flag move together, and the
    // server checks that the caller may decide it.
    final ok = await sb.rpc('review_card', params: {
      'p_uid': studentUid,
      'p_approve': approve,
      'p_reason': reason,
    });
    if (ok != true) throw StateError('refused');
  }

  @override
  Future<List<PendingTeacher>> listPendingTeachers() async {
    final rows = await sb
        .from('profiles')
        .select('id, first_name, last_name, email')
        .eq('role', 'teacher')
        .eq('approved', false);
    final out = [
      for (final r in rows)
        PendingTeacher(
          uid: r['id'].toString(),
          name: '${r['first_name'] ?? ''} ${r['last_name'] ?? ''}'.trim(),
          email: (r['email'] ?? '').toString(),
        )
    ];
    out.sort((a, b) => a.name.compareTo(b.name));
    return out;
  }

  @override
  Future<void> decideTeacher(String teacherUid, {required bool approve}) async {
    // The manager's decision goes through the server, which is the only place
    // allowed to write approval on someone else's row.
    final ok = await sb.rpc('decide_teacher', params: {
      'p_uid': teacherUid,
      'p_approve': approve,
    });
    if (ok != true) throw StateError('refused');
  }
}
