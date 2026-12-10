import 'package:cloud_firestore/cloud_firestore.dart';

import 'notices.dart';

export 'notices.dart';

/// A teacher who signed up and is waiting for an admin's approval.
class TeacherRequest {
  final String uid, name, email, specialty, institution;
  const TeacherRequest({required this.uid, required this.name, this.email = '', this.specialty = '', this.institution = ''});
}

/// One account as the admin list shows it.
class AccountRow {
  final String uid, role, name, email;
  final bool approved;
  final bool suspended;

  /// What a student typed at sign-up: registration number, specialty, year and
  /// group. Empty on a teacher's row.
  final String bac, specialty, year, group;

  /// True once a teacher has approved the student's card photo.
  final bool verified;
  const AccountRow({
    required this.uid,
    required this.role,
    required this.name,
    this.email = '',
    this.approved = false,
    this.suspended = false,
    this.bac = '',
    this.specialty = '',
    this.year = '',
    this.group = '',
    this.verified = false,
  });
  bool get isTeacher => role == 'teacher';
  bool get isStudent => role == 'student';

  AccountRow copyWith({bool? verified}) => AccountRow(
        uid: uid,
        role: role,
        name: name,
        email: email,
        approved: approved,
        suspended: suspended,
        bac: bac,
        specialty: specialty,
        year: year,
        group: group,
        verified: verified ?? this.verified,
      );

  /// The number the student uses to sign in to a module's portal.
  String get regNo => bac;
}

/// The numbers on the admin home.
class AdminStats {
  final int teachers, students, modules, pending;
  const AdminStats({this.teachers = 0, this.students = 0, this.modules = 0, this.pending = 0});
}

/// One published module, as the admin's catalog screen counts them.
class ModuleRow {
  final String module, specialty, year, ownerUid;

  /// The module's portal code: the catalog document id, which is also the
  /// portals document id.
  final String code;
  final List<String> groups;
  const ModuleRow({
    required this.module,
    this.specialty = '',
    this.year = '',
    this.ownerUid = '',
    this.code = '',
    this.groups = const [],
  });
}

/// One line of the managers' log.
class ActivityRow {
  final String by, action, target, detail;
  final DateTime? at;
  const ActivityRow({required this.by, this.action = '', this.target = '', this.detail = '', this.at});
  String get label => switch (action) {
        'approve' => 'قبول أستاذ',
        'reject' => 'رفض أستاذ',
        'suspend' => 'حجب حساب',
        'restore' => 'إرجاع حساب',
        'promote' => 'ترقية إلى مدير',
        'delete_teacher' => 'حذف أستاذ',
        'notice' => 'إعلان جديد',
        'catalog' => 'تعديل الكتالوج',
        'settings' => 'تغيير الإعدادات',
        'group' => 'تغيير فوج طالب',
        'module.add' => 'إضافة مقياس',
        'module.delete' => 'حذف مقياس',
        _ => action.isEmpty ? 'إجراء' : action,
      };
}

/// What the manager keeps in settings/registration: whether sign-up is open,
/// and the academic year shown across the apps.
class AdminSettings {
  final bool registrationOpen;
  final String year;
  const AdminSettings({this.registrationOpen = true, this.year = ''});
}

/// One module as the reports screen counts it.
class ModuleReport {
  final String code, module, specialty, year, ownerUid;
  final int students;
  final double? average, attendance;
  const ModuleReport({
    required this.code,
    this.module = '',
    this.specialty = '',
    this.year = '',
    this.ownerUid = '',
    this.students = 0,
    this.average,
    this.attendance,
  });
}

/// The platform lists the admin controls. Teachers publish against them.
class PlatformCatalog {
  final List<String> specialties, years, groups;
  const PlatformCatalog({this.specialties = const [], this.years = const [], this.groups = const []});
  bool get isEmpty => specialties.isEmpty && years.isEmpty && groups.isEmpty;
}

/// A platform-wide notice shown as a banner on the home screens.
/// A student card photo waiting for the managers' decision.
class CardRequest {
  final String uid, name, specialty, year, group, imageB64;
  const CardRequest({
    required this.uid,
    this.name = '',
    this.specialty = '',
    this.year = '',
    this.group = '',
    this.imageB64 = '',
  });
}

/// A student asking to join one module, seen from the platform side: which
/// module it is, and who is asking.
class JoinRow {
  final String code, uid;
  final String module, name, bac, specialty, year, group;
  const JoinRow({
    required this.code,
    required this.uid,
    this.module = '',
    this.name = '',
    this.bac = '',
    this.specialty = '',
    this.year = '',
    this.group = '',
  });
}

/// Admin side of the platform: teacher approvals, account state, the platform
/// lists and notices. In-memory fake for tests is [MemoryAdminStore].
abstract class AdminStore {
  String get uid;

  /// Teachers waiting for approval, oldest first.
  Future<List<TeacherRequest>> pendingTeachers();

  /// Every account, teachers first.
  Future<List<AccountRow>> accounts();

  /// The counts the admin home shows.
  Future<AdminStats> stats();

  /// Every published module, for the catalog screen's counts.
  Future<List<ModuleRow>> modules();

  /// How many students sit under each teacher, by teacher uid.
  Future<Map<String, int>> studentsPerTeacher();

  Future<void> approveTeacher(String uid);

  /// Refuses a teacher: the account stays but cannot be used.
  Future<void> rejectTeacher(String uid);

  Future<void> setSuspended(String uid, {required bool suspended});

  /// Makes an approved teacher an admin. One way; nobody demotes.
  Future<void> promoteAdmin(String uid);

  Future<PlatformCatalog> loadCatalog();

  Future<void> saveCatalog(PlatformCatalog c);

  Future<void> sendNotice(String text);

  /// A notice with a headline, the way the admin screens write it.
  Future<void> sendTitledNotice(String title, String text);

  Future<List<Notice>> notices();

  Future<void> deleteNotice(String id);

  /// Removes a teacher: his own data first, then the profile. With no profile
  /// the mailbox has no role, so it cannot reach the teacher area again.
  Future<void> deleteTeacher(String uid);

  /// One line in the managers' log, written under the writer's own uid.
  Future<void> logAction({required String action, String target = '', String detail = ''});

  /// The newest log lines first.
  Future<List<ActivityRow>> activity();

  Future<AdminSettings> loadSettings();

  Future<void> saveSettings(AdminSettings s);

  /// Every published module with its student count, average and attendance.
  Future<List<ModuleReport>> reports();

  /// Student cards waiting for a decision.
  Future<List<CardRequest>> pendingCards();

  /// Accepts a card (which opens the student's account) or rejects it with a
  /// short reason. Either way the decision lands in the activity log.
  Future<void> decideCard(CardRequest c, {required bool approve, String reason = ''});

  /// Students asking to join a module, across every published module.
  Future<List<JoinRow>> pendingJoins();

  /// Accepts a join request (binding the student to the module's record for his
  /// registration number) or rejects it with a short reason.
  Future<void> decideJoin(JoinRow r, {required bool approve, String reason = ''});
}

class FirestoreAdminStore implements AdminStore {
  final FirebaseFirestore db;
  @override
  final String uid;
  FirestoreAdminStore(this.uid, {FirebaseFirestore? firestore}) : db = firestore ?? FirebaseFirestore.instance;

  AccountRow _row(String uid, Map<String, dynamic> m) => AccountRow(
        uid: uid,
        role: (m['role'] ?? '').toString(),
        name: '${(m['first'] ?? '').toString()} ${(m['last'] ?? '').toString()}'.trim(),
        email: (m['email'] ?? '').toString(),
        approved: m['approved'] != false,
        suspended: (m['status'] ?? 'active') == 'suspended',
        bac: (m['bac'] ?? '').toString(),
        specialty: (m['specialty'] ?? '').toString(),
        year: (m['year'] ?? '').toString(),
        group: (m['group'] ?? '').toString(),
        verified: m['verified'] == true,
      );

  @override
  Future<List<AccountRow>> accounts() async {
    final q = await db.collection('accounts').get();
    final rows = [for (final d in q.docs) _row(d.id, d.data())];
    rows.sort((a, b) {
      final t = (b.isTeacher ? 1 : 0) - (a.isTeacher ? 1 : 0);
      return t != 0 ? t : a.name.compareTo(b.name);
    });
    return rows;
  }

  @override
  Future<AdminStats> stats() async {
    final rows = await accounts();
    final mods = await modules();
    return AdminStats(
      teachers: rows.where((r) => r.isTeacher || r.role == 'admin').length,
      students: rows.where((r) => r.role == 'student').length,
      modules: mods.length,
      pending: rows.where((r) => r.isTeacher && !r.approved && !r.suspended).length,
    );
  }

  @override
  Future<List<ModuleRow>> modules() async {
    final q = await db.collection('catalog').limit(300).get();
    return [
      for (final d in q.docs)
        ModuleRow(
          module: (d.data()['module'] ?? '').toString(),
          specialty: (d.data()['specialty'] ?? '').toString(),
          year: (d.data()['year'] ?? '').toString(),
          ownerUid: (d.data()['ownerUid'] ?? '').toString(),
          code: d.id,
          groups: [for (final g in (d.data()['groups'] as List? ?? const [])) g.toString()],
        )
    ];
  }

  @override
  Future<List<TeacherRequest>> pendingTeachers() async {
    // One equality filter only, so no composite index is needed; the rest is
    // decided here.
    final q = await db.collection('accounts').where('role', isEqualTo: 'teacher').get();
    return [
      for (final d in q.docs)
        if (d.data()['approved'] == false && (d.data()['status'] ?? 'active') != 'suspended')
          TeacherRequest(
            uid: d.id,
            name: '${(d.data()['first'] ?? '').toString()} ${(d.data()['last'] ?? '').toString()}'.trim(),
            email: (d.data()['email'] ?? '').toString(),
            specialty: (d.data()['specialty'] ?? '').toString(),
            institution: (d.data()['institution'] ?? '').toString(),
          )
    ];
  }

  @override
  Future<void> approveTeacher(String target) => db.collection('accounts').doc(target).update({
        'approved': true,
        'approvedBy': uid,
        'approvedAt': FieldValue.serverTimestamp(),
      });

  @override
  Future<void> rejectTeacher(String target) => setSuspended(target, suspended: true);

  @override
  Future<void> setSuspended(String target, {required bool suspended}) => db.collection('accounts').doc(target).update({
        'status': suspended ? 'suspended' : 'active',
        'statusBy': uid,
        'statusAt': FieldValue.serverTimestamp(),
      });

  @override
  Future<void> promoteAdmin(String target) => db.collection('accounts').doc(target).update({'role': 'admin'});

  @override
  Future<PlatformCatalog> loadCatalog() async {
    final d = await db.collection('platform').doc('catalog').get();
    final m = d.data() ?? const <String, dynamic>{};
    List<String> list(String k) => ((m[k] as List?) ?? const []).map((e) => e.toString()).toList();
    return PlatformCatalog(specialties: list('specialties'), years: list('years'), groups: list('groups'));
  }

  /// Same normalisation the rules apply, so a teacher's published value is
  /// compared like for like.
  static String norm(String v) => v
      .toLowerCase()
      .replaceAll(RegExp('[أإآ]'), 'ا')
      .replaceAll('ة', 'ه')
      .replaceAll('ى', 'ي')
      .replaceAll(RegExp(r'[ ._-]'), '');

  @override
  Future<void> saveCatalog(PlatformCatalog c) => db.collection('platform').doc('catalog').set({
        'specialties': c.specialties,
        'years': c.years,
        'groups': c.groups,
        'specialtiesNorm': [for (final v in c.specialties) norm(v)],
        'yearsNorm': [for (final v in c.years) norm(v)],
        'updatedBy': uid,
        'updatedAt': FieldValue.serverTimestamp(),
      });

  @override
  Future<void> sendNotice(String text) => db.collection('notices').add({
        'title': '',
        'text': text,
        'by': uid,
        'at': FieldValue.serverTimestamp(),
      });

  @override
  Future<void> sendTitledNotice(String title, String text) => db.collection('notices').add({
        'title': title,
        'text': text,
        'by': uid,
        'at': FieldValue.serverTimestamp(),
      });

  @override
  Future<void> deleteNotice(String id) => db.collection('notices').doc(id).delete();

  @override
  Future<void> deleteTeacher(String uid) async {
    for (final sub in ['students', 'sessions', 'attendance', 'grades', 'private']) {
      await _clear(db.collection('users').doc(uid).collection(sub));
    }
    final cats = await db.collection('catalog').get();
    for (final d in cats.docs) {
      if ((d.data()['ownerUid'] ?? '').toString() == uid) await d.reference.delete();
    }
    final ports = await db.collection('portals').get();
    for (final p in ports.docs) {
      if ((p.data()['ownerUid'] ?? '').toString() != uid) continue;
      for (final sub in ['records', 'claims', 'requests', 'checkins', 'threads', 'submissions', 'live']) {
        await _clear(p.reference.collection(sub));
      }
      await p.reference.delete();
    }
    await db.collection('accounts').doc(uid).delete();
  }

  /// Best effort: a subcollection the rules keep closed is skipped, not fatal.
  Future<void> _clear(CollectionReference<Map<String, dynamic>> c) async {
    try {
      final q = await c.limit(300).get();
      for (final d in q.docs) {
        await d.reference.delete();
      }
    } catch (_) {}
  }

  @override
  Future<List<CardRequest>> pendingCards() async {
    final q = await db.collection('verifications').where('status', isEqualTo: 'pending').get();
    return [
      for (final d in q.docs)
        CardRequest(
          uid: d.id,
          name: (d.data()['name'] ?? '').toString(),
          specialty: (d.data()['specialty'] ?? '').toString(),
          year: (d.data()['year'] ?? '').toString(),
          group: (d.data()['group'] ?? '').toString(),
          imageB64: (d.data()['img'] ?? '').toString(),
        )
    ];
  }

  @override
  Future<void> decideCard(CardRequest c, {required bool approve, String reason = ''}) async {
    final at = FieldValue.serverTimestamp();
    final b = db.batch();
    b.update(db.collection('verifications').doc(c.uid), {
      'status': approve ? 'verified' : 'rejected',
      'reason': approve ? '' : (reason.length > 140 ? reason.substring(0, 140) : reason),
      'reviewedBy': uid,
      'reviewedAt': at,
      'img': '',
    });
    if (approve) {
      b.update(db.collection('accounts').doc(c.uid), {'verified': true, 'verifiedBy': uid, 'verifiedAt': at});
    }
    await b.commit();
    await logAction(
      action: approve ? 'قبول بطاقة' : 'رفض بطاقة',
      target: c.name.isEmpty ? c.uid : c.name,
      detail: approve ? '' : reason,
    );
  }

  @override
  Future<List<JoinRow>> pendingJoins() async {
    final portals = await db.collection('portals').get();
    final out = <JoinRow>[];
    for (final p in portals.docs) {
      try {
        final q = await p.reference.collection('requests').get();
        for (final d in q.docs) {
          final m = d.data();
          if ((m['status'] ?? 'pending').toString() != 'pending') continue;
          out.add(JoinRow(
            code: p.id,
            module: (p.data()['courseName'] ?? '').toString(),
            uid: d.id,
            name: (m['name'] ?? '').toString(),
            bac: (m['bac'] ?? '').toString(),
            specialty: (m['specialty'] ?? '').toString(),
            year: (m['year'] ?? '').toString(),
            group: (m['group'] ?? '').toString(),
          ));
        }
      } catch (_) {
        // A module whose requests the rules keep shut simply does not list.
      }
    }
    return out;
  }

  @override
  Future<void> decideJoin(JoinRow r, {required bool approve, String reason = ''}) async {
    final at = FieldValue.serverTimestamp();
    final portal = db.collection('portals').doc(r.code);
    if (approve) {
      await portal.collection('claims').doc(r.bac).set({'uid': r.uid, 'name': r.name});
    }
    await portal.collection('requests').doc(r.uid).update({
      'status': approve ? 'accepted' : 'rejected',
      'reason': approve ? '' : (reason.length > 140 ? reason.substring(0, 140) : reason),
      'decidedBy': uid,
      'decidedAt': at,
    });
    await logAction(
      action: approve ? 'قبول انضمام' : 'رفض انضمام',
      target: r.name.isEmpty ? r.uid : r.name,
      detail: approve ? r.module : [r.module, reason].where((e) => e.trim().isNotEmpty).join(' · '),
    );
  }

  @override
  Future<void> logAction({required String action, String target = '', String detail = ''}) async {
    try {
      await db.collection('activity').add({
        'by': uid,
        'at': FieldValue.serverTimestamp(),
        'action': action,
        'target': target,
        'detail': detail,
      });
    } catch (_) {
      // A failed log line never blocks the action it describes.
    }
  }

  @override
  Future<List<ActivityRow>> activity() async {
    final q = await db.collection('activity').orderBy('at', descending: true).limit(60).get();
    return [
      for (final d in q.docs)
        ActivityRow(
          by: (d.data()['by'] ?? '').toString(),
          action: (d.data()['action'] ?? '').toString(),
          target: (d.data()['target'] ?? '').toString(),
          detail: (d.data()['detail'] ?? '').toString(),
          at: (d.data()['at'] is Timestamp) ? (d.data()['at'] as Timestamp).toDate() : null,
        )
    ];
  }

  @override
  Future<AdminSettings> loadSettings() async {
    try {
      final d = await db.collection('settings').doc('registration').get();
      final m = d.data() ?? const <String, dynamic>{};
      return AdminSettings(registrationOpen: m['open'] != false, year: (m['year'] ?? '').toString());
    } catch (_) {
      return const AdminSettings();
    }
  }

  @override
  Future<void> saveSettings(AdminSettings s) => db.collection('settings').doc('registration').set({
        'open': s.registrationOpen,
        'year': s.year,
        'by': uid,
        'at': FieldValue.serverTimestamp(),
      });

  @override
  Future<List<ModuleReport>> reports() async {
    final mods = await modules();
    final ports = await db.collection('portals').get();
    final byCode = {for (final p in ports.docs) p.id: p.reference};
    final out = <ModuleReport>[];
    for (final m in mods) {
      final ref = byCode[m.code];
      var count = 0;
      final avgs = <double>[];
      final atts = <double>[];
      if (ref != null) {
        try {
          final recs = await ref.collection('records').limit(500).get();
          for (final r in recs.docs) {
            count++;
            final a = r.data()['average'];
            final t = r.data()['attendanceRate'];
            if (a is num) avgs.add(a.toDouble());
            if (t is num) atts.add(t.toDouble());
          }
        } catch (_) {}
      }
      double? mean(List<double> v) => v.isEmpty ? null : v.reduce((a, b) => a + b) / v.length;
      out.add(ModuleReport(
        code: m.code,
        module: m.module,
        specialty: m.specialty,
        year: m.year,
        ownerUid: m.ownerUid,
        students: count,
        average: mean(avgs),
        attendance: mean(atts),
      ));
    }
    out.sort((a, b) => a.module.compareTo(b.module));
    return out;
  }

  @override
  Future<List<Notice>> notices() async {
    final q = await db.collection('notices').orderBy('at', descending: true).limit(20).get();
    return [
      for (final d in q.docs)
        Notice(
          id: d.id,
          title: (d.data()['title'] ?? '').toString(),
          text: (d.data()['text'] ?? '').toString(),
          by: (d.data()['by'] ?? '').toString(),
          at: (d.data()['at'] as Timestamp?)?.toDate(),
        )
    ];
  }
  @override
  Future<Map<String, int>> studentsPerTeacher() async {
    final out = <String, int>{};
    final list = [
      for (final r in await accounts())
        if (r.isTeacher || r.role == 'admin') r.uid
    ];
    await Future.wait([
      for (final t in list)
        db
            .collection('users')
            .doc(t)
            .collection('students')
            .get()
            .then((q) => out[t] = q.size)
            .catchError((Object _) => out[t] = 0),
    ]);
    return out;
  }
}

/// In-memory store for tests and previews.
class MemoryAdminStore implements AdminStore {
  @override
  final String uid;
  MemoryAdminStore({this.uid = 'admin1'});

  final List<AccountRow> rows = [];
  final List<Notice> sent = [];
  final List<ModuleRow> published = [];
  PlatformCatalog catalog = const PlatformCatalog();

  @override
  Future<List<AccountRow>> accounts() async => List.of(rows);

  @override
  Future<AdminStats> stats() async => AdminStats(
        teachers: rows.where((r) => r.isTeacher || r.role == 'admin').length,
        students: rows.where((r) => r.role == 'student').length,
        modules: published.length,
        pending: rows.where((r) => r.isTeacher && !r.approved && !r.suspended).length,
      );

  @override
  Future<List<ModuleRow>> modules() async => List.of(published);

  /// Students under each teacher, for tests and previews.
  final Map<String, int> studentsByTeacher = {};

  @override
  Future<Map<String, int>> studentsPerTeacher() async => Map.of(studentsByTeacher);

  @override
  Future<List<TeacherRequest>> pendingTeachers() async => [
        for (final r in rows)
          if (r.isTeacher && !r.approved && !r.suspended)
            TeacherRequest(uid: r.uid, name: r.name, email: r.email),
      ];

  void _set(String target, AccountRow Function(AccountRow) f) {
    final i = rows.indexWhere((e) => e.uid == target);
    if (i >= 0) rows[i] = f(rows[i]);
  }

  @override
  Future<void> approveTeacher(String target) async => _set(
      target, (r) => AccountRow(uid: r.uid, role: r.role, name: r.name, email: r.email, approved: true, suspended: r.suspended));

  @override
  Future<void> rejectTeacher(String target) => setSuspended(target, suspended: true);

  @override
  Future<void> setSuspended(String target, {required bool suspended}) async => _set(
      target, (r) => AccountRow(uid: r.uid, role: r.role, name: r.name, email: r.email, approved: r.approved, suspended: suspended));

  @override
  Future<void> promoteAdmin(String target) async => _set(
      target, (r) => AccountRow(uid: r.uid, role: 'admin', name: r.name, email: r.email, approved: r.approved, suspended: r.suspended));

  @override
  Future<PlatformCatalog> loadCatalog() async => catalog;

  @override
  Future<void> saveCatalog(PlatformCatalog c) async => catalog = c;

  @override
  Future<void> sendNotice(String text) => sendTitledNotice('', text);

  @override
  Future<void> sendTitledNotice(String title, String text) async =>
      sent.add(Notice(id: 'n${sent.length}', title: title, text: text, by: uid, at: DateTime.now()));

  @override
  Future<void> deleteNotice(String id) async => sent.removeWhere((n) => n.id == id);

  @override
  Future<List<Notice>> notices() async => List.of(sent.reversed);

  final List<ActivityRow> log = [];
  AdminSettings settings = const AdminSettings();
  final Map<String, ModuleReport> reportRows = {};

  @override
  Future<void> deleteTeacher(String uid) async {
    rows.removeWhere((r) => r.uid == uid);
    published.removeWhere((m) => m.ownerUid == uid);
  }

  @override
  Future<void> logAction({required String action, String target = '', String detail = ''}) async =>
      log.insert(0, ActivityRow(by: uid, action: action, target: target, detail: detail, at: DateTime.now()));

  @override
  Future<List<ActivityRow>> activity() async => List.of(log);

  @override
  Future<AdminSettings> loadSettings() async => settings;

  @override
  Future<void> saveSettings(AdminSettings s) async => settings = s;

  @override
  Future<List<ModuleReport>> reports() async => reportRows.values.toList();

  final List<CardRequest> cards = [];
  final List<JoinRow> joins = [];

  @override
  Future<List<CardRequest>> pendingCards() async => List.of(cards);

  @override
  Future<void> decideCard(CardRequest c, {required bool approve, String reason = ''}) async {
    cards.removeWhere((e) => e.uid == c.uid);
    if (approve) {
      final i = rows.indexWhere((r) => r.uid == c.uid);
      if (i >= 0) rows[i] = rows[i].copyWith(verified: true);
    }
    await logAction(action: approve ? 'قبول بطاقة' : 'رفض بطاقة', target: c.name, detail: approve ? '' : reason);
  }

  @override
  Future<List<JoinRow>> pendingJoins() async => List.of(joins);

  @override
  Future<void> decideJoin(JoinRow r, {required bool approve, String reason = ''}) async {
    joins.removeWhere((e) => e.code == r.code && e.uid == r.uid);
    await logAction(
      action: approve ? 'قبول انضمام' : 'رفض انضمام',
      target: r.name,
      detail: approve ? r.module : [r.module, reason].where((e) => e.trim().isNotEmpty).join(' · '),
    );
  }
}

/// The newest platform notice. Any signed-in user reads it; the home screens
