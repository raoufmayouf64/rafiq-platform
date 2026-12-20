import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuth;
import 'data/backend.dart';

import 'update_check.dart';

/// One problem sent from «عندي مشكل».
///
/// It carries what the person wrote, who they are, and the build they were on,
/// so nothing has to be asked back. [read] is set the first time the owner
/// opens it.
class ProblemReport {
  final String id;
  final String text;
  final String name;
  final String role;
  final String uid;
  final int build;
  final String version;
  final DateTime? at;
  final bool read;

  const ProblemReport({
    required this.id,
    required this.text,
    required this.name,
    required this.role,
    this.uid = '',
    this.build = 0,
    this.version = '',
    this.at,
    this.read = false,
  });

  factory ProblemReport.fromDoc(String id, Map<String, dynamic> d) {
    final at = d['at'];
    return ProblemReport(
      id: id,
      text: (d['text'] ?? '').toString(),
      name: (d['name'] ?? '').toString(),
      role: (d['role'] ?? '').toString(),
      uid: (d['uid'] ?? '').toString(),
      build: (d['build'] is num) ? (d['build'] as num).toInt() : 0,
      version: (d['version'] ?? '').toString(),
      at: at is Timestamp ? at.toDate() : null,
      read: d['read'] == true,
    );
  }

  /// «أستاذ» or «طالب», as the sender's account says.
  String get roleLabel => role == 'student' ? 'طالب' : 'أستاذ';

  /// The build line under the name.
  String get buildLabel => 'الإصدار $version · بناء $build';
}

/// Where the reports live: written by whoever has a problem, read by the
/// platform's owner alone.
abstract class ReportsSource {
  Future<void> send({required String text, required String name, required String role});

  Stream<List<ProblemReport>> watch();

  Future<void> markRead(String id);
}

/// The real one: one collection, newest first.
///
/// The rules are the gate: anyone signed in may add their own report, and only
/// the admin account may read the list or mark anything read.
class FirestoreReports implements ReportsSource {
  final FirebaseFirestore _db;

  FirestoreReports([FirebaseFirestore? db]) : _db = db ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _col => _db.collection('reports');

  @override
  Future<void> send({required String text, required String name, required String role}) async {
    final body = text.trim();
    if (body.isEmpty) return;
    await _col.add({
      'text': body,
      'name': name.trim(),
      'role': role,
      'uid': currentUid ?? '',
      'build': kBuildNumber,
      'version': kVersionName,
      'at': FieldValue.serverTimestamp(),
      'read': false,
    });
  }

  @override
  Stream<List<ProblemReport>> watch() => _col
      .orderBy('at', descending: true)
      .limit(300)
      .snapshots()
      .map((s) => [for (final d in s.docs) ProblemReport.fromDoc(d.id, d.data())]);

  @override
  Future<void> markRead(String id) => _col.doc(id).update({'read': true});
}

/// The time as a person reads it: «اليوم · 21:04», «أمس · 18:30», or the date.
String reportTime(DateTime? at, {DateTime? now}) {
  if (at == null) return 'الآن';
  final n = now ?? DateTime.now();
  final d = at.toLocal();
  final today = DateTime(n.year, n.month, n.day);
  final day = DateTime(d.year, d.month, d.day);
  final diff = today.difference(day).inDays;
  final hh = d.hour.toString().padLeft(2, '0');
  final mm = d.minute.toString().padLeft(2, '0');
  if (diff == 0) return 'اليوم · $hh:$mm';
  if (diff == 1) return 'أمس · $hh:$mm';
  return '${d.day}/${d.month} · $hh:$mm';
}
