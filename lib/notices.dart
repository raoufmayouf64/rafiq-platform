import 'package:cloud_firestore/cloud_firestore.dart';

import 'data/sb.dart';

/// One platform notice. An admin writes it in the manager app; every
/// signed-in user reads it, and the home screens show the newest as a banner.
class Notice {
  final String id, title, text, by;
  final DateTime? at;
  const Notice({required this.id, required this.text, this.title = '', this.by = '', this.at});
}

/// The newest notice, or null when there is none or there is no connection.
Future<Notice?> latestNotice({FirebaseFirestore? db}) async {
  if (kUseSupabase) {
    try {
      final r = await sb.from('notices').select().order('at', ascending: false).limit(1);
      if (r.isEmpty) return null;
      final m = r.first;
      return Notice(
        id: m['id'].toString(),
        title: (m['title'] ?? '').toString(),
        text: (m['body'] ?? '').toString(),
        by: (m['by_name'] ?? '').toString(),
        at: DateTime.tryParse((m['at'] ?? '').toString())?.toLocal(),
      );
    } catch (_) {
      return null;
    }
  }
  final q = await (db ?? FirebaseFirestore.instance)
      .collection('notices')
      .orderBy('at', descending: true)
      .limit(1)
      .get();
  if (q.docs.isEmpty) return null;
  final d = q.docs.first;
  return Notice(
    id: d.id,
    title: (d.data()['title'] ?? '').toString(),
    text: (d.data()['text'] ?? '').toString(),
    by: (d.data()['by'] ?? '').toString(),
    at: (d.data()['at'] as Timestamp?)?.toDate(),
  );
}
