import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'models.dart';

/// The last copy of the module the app read, kept on the phone.
///
/// A teacher who walks into a room with no signal should still see his
/// students, his marks and his attendance as he left them, and should be told
/// plainly that this is the last copy rather than be shown an empty screen.
/// Nothing here is written back to the server: a change made without a
/// connection is refused by the same save it always was, and the copy on the
/// phone is only ever replaced by a snapshot that came from the server.
class OfflineCache {
  static const _file = 'rafiq_last_snapshot.json';

  /// A test points the copy at a temporary directory instead of the phone's.
  static String? overrideDir;

  static Future<File?> _path() async {
    if (overrideDir != null) return File('$overrideDir/$_file');
    try {
      final dir = await getApplicationDocumentsDirectory();
      return File('${dir.path}/$_file');
    } catch (_) {
      return null;
    }
  }

  static Future<void> save(Snapshot s) async {
    final f = await _path();
    if (f == null) return;
    try {
      await f.writeAsString(jsonEncode({
        'at': DateTime.now().toUtc().toIso8601String(),
        'course': s.course.toMap(),
        'students': [
          for (final st in s.students) {'id': st.id, ...st.toMap()},
        ],
        'sessions': [
          for (final x in s.sessions) {'id': x.id, ...x.toMap()},
        ],
        'attendance': {
          for (final e in s.attendance.entries)
            e.key: {for (final a in e.value.entries) a.key: a.value.name},
        },
        'grades': {
          for (final e in s.grades.entries) e.key: e.value.toMap(),
        },
      }));
    } catch (_) {
      // A full disk or a locked file costs the copy, never the session.
    }
  }

  /// The last copy, or null when there is none or it cannot be read.
  static Future<(Snapshot, DateTime)?> load() async {
    final f = await _path();
    if (f == null || !await f.exists()) return null;
    try {
      final m = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
      final at = DateTime.tryParse((m['at'] ?? '').toString())?.toLocal();
      final att = <String, Map<String, AttStatus>>{};
      final rawAtt = (m['attendance'] ?? const {}) as Map<String, dynamic>;
      for (final e in rawAtt.entries) {
        final inner = (e.value ?? const {}) as Map<String, dynamic>;
        att[e.key] = {
          for (final a in inner.entries)
            a.key: AttStatus.values.firstWhere(
              (v) => v.name == a.value,
              orElse: () => AttStatus.present,
            ),
        };
      }
      final snap = Snapshot(
        course: Course.fromMap((m['course'] ?? const {}) as Map<String, dynamic>),
        students: [
          for (final r in (m['students'] as List? ?? const []))
            Student.fromMap((r['id'] ?? '').toString(), r as Map<String, dynamic>),
        ],
        sessions: [
          for (final r in (m['sessions'] as List? ?? const []))
            Session.fromMap((r['id'] ?? '').toString(), r as Map<String, dynamic>),
        ],
        attendance: att,
        grades: {
          for (final e in ((m['grades'] ?? const {}) as Map<String, dynamic>).entries)
            e.key: ManualGrades.fromMap(e.value as Map<String, dynamic>),
        },
      );
      return (snap, at ?? DateTime.now());
    } catch (_) {
      return null;
    }
  }

  /// Whether the copy on the phone was written by a different account. A
  /// snapshot belongs to whoever was signed in when it was saved, and it must
  /// never surface for someone else.
  static bool belongsToAnother(String? previousUid, String? nextUid) =>
      previousUid != null && nextUid != null && previousUid != nextUid;

  static Future<void> clear() async {
    final f = await _path();
    try {
      if (f != null && await f.exists()) await f.delete();
    } catch (_) {}
  }
}
