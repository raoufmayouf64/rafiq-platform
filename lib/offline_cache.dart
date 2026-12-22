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
  /// A test points the copy at a temporary directory instead of the phone's.
  static String? overrideDir;

  static Future<File?> _path(String owner) async {
    final key = base64Url.encode(utf8.encode(owner));
    final name = 'rafiq_snapshot_$key.json';
    if (overrideDir != null) return File('$overrideDir/$name');
    try {
      final dir = await getApplicationDocumentsDirectory();
      return File('${dir.path}/$name');
    } catch (_) {
      return null;
    }
  }

  static Future<void> save(Snapshot s, {required String owner}) async {
    if (owner.isEmpty) return;
    final f = await _path(owner);
    if (f == null) return;
    File? pending;
    try {
      final tmp = await f.parent.createTemp('.rafiq-snapshot-');
      pending = File('${tmp.path}/snapshot.json');
      await pending.writeAsString(jsonEncode({
        'owner': owner,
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
      await pending.rename(f.path);
    } catch (_) {
      // A full disk or a locked file costs the copy, never the session.
    } finally {
      try {
        await pending?.parent.delete(recursive: true);
      } catch (_) {}
    }
  }

  /// The last copy, or null when there is none or it cannot be read.
  static Future<(Snapshot, DateTime)?> load({required String owner}) async {
    if (owner.isEmpty) return null;
    final f = await _path(owner);
    if (f == null || !await f.exists()) return null;
    try {
      final m = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
      if (m['owner'] != owner) return null; // Old untagged copies are not safe either.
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
}
