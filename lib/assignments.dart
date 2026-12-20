import 'package:cloud_firestore/cloud_firestore.dart';

import 'models.dart';

/// The assignment: one teacher's section of a module for one academic year,
/// carrying the groups he covers. The module itself stays the department's
/// record; the assignment is what a teacher works inside.
///
/// This build writes assignments beside everything that exists today and reads
/// nothing differently, so the build already on phones keeps working while the
/// new one lands.
class Assignment {
  final String id, moduleId, teacherUid, yearKey, portalCode;
  final List<String> groups;
  const Assignment({
    required this.id,
    required this.moduleId,
    required this.teacherUid,
    required this.yearKey,
    required this.groups,
    this.portalCode = '',
  });

  factory Assignment.fromDoc(String id, Map<String, dynamic> m) => Assignment(
        id: id,
        moduleId: (m['moduleId'] ?? '').toString(),
        teacherUid: (m['teacherUid'] ?? '').toString(),
        yearKey: (m['yearKey'] ?? '').toString(),
        portalCode: (m['portalCode'] ?? '').toString(),
        groups: ((m['groups'] as List?) ?? const []).map((e) => e.toString()).toList(),
      );

  static String idOf(String moduleId, String yearKey, String teacherUid) =>
      '${moduleId}__${yearKey}__$teacherUid';
}

/// One group of a module for one year can belong to one teacher only.
String lockIdOf(String moduleId, String yearKey, String groupKey) =>
    '${moduleId}__${yearKey}__$groupKey';

/// The document written when a teacher first claims groups in a module. It
/// carries the groups he is claiming because the rules refuse an assignment
/// with an empty list, and a group lock is only allowed once this exists.
Map<String, dynamic> assignmentSeed({
  required String moduleId,
  required String teacherUid,
  required String yearKey,
  required String portalCode,
  required List<String> groups,
}) =>
    {
      'moduleId': moduleId,
      'teacherUid': teacherUid,
      'yearKey': yearKey,
      'groups': List<String>.of(groups),
      'portalCode': portalCode,
      'createdAt': FieldValue.serverTimestamp(),
    };

/// The academic year as a key, so «ليسانس 1» and «ليسانس1» are the same year.
String yearKeyOf(String level) => Student.normKey(level);

/// A group as a key: «فوج 7» and «07» and «7» all become "7"; anything else
/// keeps its normalised words, so «فوج 7 · مجموعة 2» stays its own section.
String canonicalGroup(String g) {
  var k = Student.groupKey(g);
  if (RegExp(r'^[0-9]+$').hasMatch(k)) {
    k = k.replaceFirst(RegExp(r'^0+(?=[0-9])'), '');
  }
  return k;
}

/// How a group is named on screen: a bare number keeps the word the teacher
/// says in class («فوج 1»), and a name he typed himself («مجموعة أ»,
/// «فوج النخبة», «G1») is shown exactly as he wrote it, never with «الفوج»
/// glued in front of it.
String groupDisplayLabel(String g) {
  final s = g.trim();
  if (s.isEmpty) return 'بلا فوج';
  if (s.contains('فوج')) return s;
  if (RegExp(r'^[0-9]+$').hasMatch(s)) return 'فوج $s';
  return s;
}

/// What the catalog should list as this module's groups: the groups he picked
/// when he picked any, and the roster's distinct groups only when he has picked
/// none yet - which is how a build from before the assignment kept working.
List<String> catalogGroupsFor({required List<String> picked, required Iterable<String> rosterGroups}) {
  List<String> clean(Iterable<String> v) =>
      v.map((e) => e.trim()).where((e) => e.isNotEmpty).toSet().toList()..sort();
  final p = clean(picked);
  return p.isNotEmpty ? p : clean(rosterGroups);
}

/// What came of asking for a set of groups.
class GroupClaim {
  final List<String> mine;
  final List<TakenGroup> taken;
  const GroupClaim({this.mine = const [], this.taken = const []});
  bool get clean => taken.isEmpty;
}

class TakenGroup {
  final String groupKey;
  final String teacherName;
  const TakenGroup(this.groupKey, this.teacherName);
}

/// Who holds which group of a module for a year, whichever database is behind
/// it.
abstract class AssignmentService {
  Future<List<TakenGroup>> takenGroups(String moduleId, String yearKey);
  Future<GroupClaim> claimGroups({
    required String moduleId,
    required String moduleName,
    required String specialty,
    required String year,
    required String portalCode,
    required String teacherUid,
    required List<String> groups,
  });
  Future<List<String>> myGroups(String moduleId, String yearKey, String teacherUid);
}

class FirestoreAssignmentService implements AssignmentService {
  FirestoreAssignmentService({FirebaseFirestore? db}) : db = db ?? FirebaseFirestore.instance;
  final FirebaseFirestore db;

  /// The groups of this module and year that already belong to someone else,
  /// with the teacher's name so the message can be plain.
  @override
  Future<List<TakenGroup>> takenGroups(String moduleId, String yearKey) async {
    final snap = await db
        .collection('groupLocks')
        .where('moduleId', isEqualTo: moduleId)
        .where('yearKey', isEqualTo: yearKey)
        .get();
    final out = <TakenGroup>[];
    for (final d in snap.docs) {
      final uid = (d.data()['teacherUid'] ?? '').toString();
      out.add(TakenGroup((d.data()['groupKey'] ?? '').toString(), await _teacherName(uid)));
    }
    return out;
  }

  Future<String> _teacherName(String uid) async {
    if (uid.isEmpty) return '';
    try {
      final d = await db.collection('accounts').doc(uid).get();
      final m = d.data();
      if (m == null) return '';
      final n = '${m['first'] ?? ''} ${m['last'] ?? ''}'.trim();
      return n;
    } catch (_) {
      return '';
    }
  }

  /// Writes the assignment and claims each group. Groups already held by
  /// another teacher come back in `taken`; the rest are his, and the refusal
  /// itself happens in the security rules, not in this function.
  @override
  Future<GroupClaim> claimGroups({
    required String moduleId,
    required String moduleName,
    required String specialty,
    required String year,
    required String portalCode,
    required String teacherUid,
    required List<String> groups,
  }) async {
    final yk = yearKeyOf(year);
    final keys = <String>[];
    for (final g in groups) {
      final k = canonicalGroup(g);
      if (k.isNotEmpty && !keys.contains(k)) keys.add(k);
    }

    // The department record, once. A second teacher of the same module finds
    // it already there and that is fine.
    final mod = db.collection('modules').doc(moduleId);
    try {
      final cur = await mod.get();
      if (!cur.exists) {
        await mod.set({
          'name': moduleName,
          'code': portalCode,
          'specialty': specialty,
          'year': year,
          'coefficient': '',
          'createdBy': teacherUid,
          'createdAt': FieldValue.serverTimestamp(),
        });
      }
    } on FirebaseException {
      // Someone else created it first; the assignment below is what matters.
    }

    final id = Assignment.idOf(moduleId, yk, teacherUid);
    final asg = db.collection('assignments').doc(id);
    final mine = <String>[];
    final taken = <TakenGroup>[];

    // The assignment first, because a lock points at it. It is written with
    // the groups he is claiming, not empty: the rules refuse an assignment
    // with no groups, and a lock is only allowed once his assignment exists.
    // Written empty, the assignment never appeared, every lock was then
    // refused, and the screen said «مأخوذ من أستاذ آخر» about a free name.
    if (keys.isNotEmpty) {
      try {
        final cur = await asg.get();
        if (!cur.exists) {
          await asg.set(assignmentSeed(
            moduleId: moduleId,
            teacherUid: teacherUid,
            yearKey: yk,
            portalCode: portalCode,
            groups: keys,
          ));
        }
      } on FirebaseException catch (e) {
        if (e.code != 'permission-denied') rethrow;
      }
    }

    for (final k in keys) {
      final ref = db.collection('groupLocks').doc(lockIdOf(moduleId, yk, k));
      try {
        await ref.set({
          'moduleId': moduleId,
          'yearKey': yk,
          'groupKey': k,
          'assignmentId': id,
          'teacherUid': teacherUid,
          'createdAt': FieldValue.serverTimestamp(),
        });
        mine.add(k);
      } on FirebaseException catch (e) {
        if (e.code != 'permission-denied') rethrow;
        // Denied. Only call it taken when somebody else really holds it; if
        // the lock is not there, the save itself failed and naming a
        // colleague would be a lie about a name that is free.
        var holder = '';
        var exists = false;
        try {
          final d = await ref.get();
          exists = d.exists;
          holder = (d.data()?['teacherUid'] ?? '').toString();
        } catch (_) {}
        if (!exists) rethrow;
        taken.add(TakenGroup(k, await _teacherName(holder)));
      }
    }

    // His assignment carries what he actually holds.
    final keep = <String>[];
    for (final g in groups) {
      final k = canonicalGroup(g);
      if (mine.contains(k) && !keep.contains(g.trim())) keep.add(g.trim());
    }
    if (keep.isNotEmpty) {
      try {
        await asg.update({'groups': keep});
      } on FirebaseException catch (e) {
        if (e.code != 'permission-denied') rethrow;
      }
    }
    return GroupClaim(mine: keep, taken: taken);
  }

  /// The groups this teacher holds for a module and year, as written.
  @override
  Future<List<String>> myGroups(String moduleId, String yearKey, String teacherUid) async {
    try {
      final d = await db
          .collection('assignments')
          .doc(Assignment.idOf(moduleId, yearKey, teacherUid))
          .get();
      final m = d.data();
      if (m == null) return const [];
      return ((m['groups'] as List?) ?? const []).map((e) => e.toString()).toList();
    } catch (_) {
      return const [];
    }
  }
}
