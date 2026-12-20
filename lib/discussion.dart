import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'data/sb.dart';
import 'data/supabase_discussion.dart';

/// One message in a module's shared space.
class DiscussionMsg {
  /// 's' = student, 't' = teacher.
  final String from;
  final String uid;
  final String name;
  final String text;
  final int at; // milliseconds since epoch
  const DiscussionMsg({required this.from, this.uid = '', this.name = '', required this.text, required this.at});

  bool get byTeacher => from == 't';
}

const int kSpaceMaxLen = 1000;

/// The module's shared discussion: one thread that the module's teacher and
/// every student attached to that module read and write, stored under the
/// module's own portal so it disappears with the module and never mixes with
/// another one.
///
/// portals/{code}/discussion/{msg} and portals/{code}/members/{uid}
abstract class DiscussionSource {
  Stream<List<DiscussionMsg>> watch(String code);

  /// [name] is shown beside the message so the thread reads like a room.
  Future<void> send(String code, String text, {required bool asTeacher, required String uid, required String name});

  /// Registers a student of the module in its shared space, so the thread can
  /// be read by exactly the people of that module. Safe to call repeatedly.
  Future<void> join(String code, {required String uid, required String reg, required String name});
}

class FirestoreDiscussion implements DiscussionSource {
  CollectionReference<Map<String, dynamic>> _c(String code) =>
      FirebaseFirestore.instance.collection('portals').doc(code.trim()).collection('discussion');

  @override
  Stream<List<DiscussionMsg>> watch(String code) => _c(code).orderBy('at').limitToLast(300).snapshots().map((q) => [
        for (final d in q.docs)
          DiscussionMsg(
            from: (d.data()['from'] ?? '').toString(),
            uid: (d.data()['uid'] ?? '').toString(),
            name: (d.data()['name'] ?? '').toString(),
            text: (d.data()['text'] ?? '').toString(),
            at: (d.data()['at'] as num?)?.toInt() ?? 0,
          )
      ]);

  @override
  Future<void> send(String code, String text, {required bool asTeacher, required String uid, required String name}) async {
    final t = text.trim();
    if (t.isEmpty || t.length > kSpaceMaxLen) throw ArgumentError('bad message');
    await _c(code).doc().set({
      'from': asTeacher ? 't' : 's',
      'uid': uid,
      'name': name.length > 120 ? name.substring(0, 120) : name,
      'text': t,
      'at': DateTime.now().millisecondsSinceEpoch,
    });
  }

  @override
  Future<void> join(String code, {required String uid, required String reg, required String name}) async {
    await FirebaseFirestore.instance
        .collection('portals')
        .doc(code.trim())
        .collection('members')
        .doc(uid)
        .set({'uid': uid, 'reg': reg.trim(), 'name': name.length > 120 ? name.substring(0, 120) : name});
  }
}

/// In-memory space used by tests and screenshot renders.
class MemoryDiscussion implements DiscussionSource {
  final Map<String, List<DiscussionMsg>> _m = {};
  final Map<String, Map<String, String>> _members = {};
  final _c = StreamController<void>.broadcast();

  Map<String, String> members(String code) => _members[code] ?? const {};

  void seed(String code, List<DiscussionMsg> msgs) => _m[code] = [...msgs];

  @override
  Stream<List<DiscussionMsg>> watch(String code) async* {
    yield List.of(_m[code] ?? const []);
    await for (final _ in _c.stream) {
      yield List.of(_m[code] ?? const []);
    }
  }

  @override
  Future<void> send(String code, String text, {required bool asTeacher, required String uid, required String name}) async {
    final t = text.trim();
    if (t.isEmpty || t.length > kSpaceMaxLen) throw ArgumentError('bad message');
    (_m[code] ??= []).add(DiscussionMsg(
        from: asTeacher ? 't' : 's', uid: uid, name: name, text: t, at: DateTime.now().millisecondsSinceEpoch));
    _c.add(null);
  }

  @override
  Future<void> join(String code, {required String uid, required String reg, required String name}) async {
    (_members[code] ??= {})[uid] = name;
  }
}

/// The discussion backend. Tests replace it.
DiscussionSource discussionSource = kUseSupabase ? SupabaseDiscussion() : FirestoreDiscussion();
