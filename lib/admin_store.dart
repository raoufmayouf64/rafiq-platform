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
  final List<String> groups;
  const ModuleRow({required this.module, this.specialty = '', this.year = '', this.ownerUid = '', this.groups = const []});
}

/// The platform lists the admin controls. Teachers publish against them.
class PlatformCatalog {
  final List<String> specialties, years, groups;
  const PlatformCatalog({this.specialties = const [], this.years = const [], this.groups = const []});
  bool get isEmpty => specialties.isEmpty && years.isEmpty && groups.isEmpty;
}

/// A platform-wide notice shown as a banner on the home screens.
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
}

/// The newest platform notice. Any signed-in user reads it; the home screens
