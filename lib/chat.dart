import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'data/sb.dart';
import 'data/supabase_chat.dart';

/// One message in a student's thread with the module teacher.
class ChatMsg {
  /// 's' = student, 't' = teacher.
  final String from;
  final String text;
  final int at; // milliseconds since epoch
  const ChatMsg({required this.from, required this.text, required this.at});
}

/// Summary of one student's thread, shown in the teacher's inbox.
class ChatThread {
  final String reg, name, lastText, lastFrom;
  final int lastAt;
  const ChatThread({required this.reg, this.name = '', this.lastText = '', this.lastFrom = '', this.lastAt = 0});
}

const int kChatMaxLen = 1000;

/// Messages between a student and the teacher of a module. Stored under the
/// module's portal: portals/{code}/threads/{reg} and its msgs.
abstract class ChatSource {
  Stream<List<ChatMsg>> messages(String code, String reg);
  Future<ChatThread?> thread(String code, String reg);
  Future<List<ChatThread>> threads(String code);

  /// [fromTeacher] false means the signed-in student writes. [name] is the
  /// student's name, kept on the thread so the teacher's inbox can show it.
  Future<void> send(String code, String reg, String name, String text, {required bool fromTeacher});
}

class FirestoreChat implements ChatSource {
  DocumentReference<Map<String, dynamic>> _t(String code, String reg) =>
      FirebaseFirestore.instance.collection('portals').doc(code.trim()).collection('threads').doc(reg.trim());

  @override
  Stream<List<ChatMsg>> messages(String code, String reg) =>
      _t(code, reg).collection('msgs').orderBy('at').snapshots().map((q) => [
            for (final d in q.docs)
              ChatMsg(
                from: (d.data()['from'] ?? '').toString(),
                text: (d.data()['text'] ?? '').toString(),
                at: (d.data()['at'] as num?)?.toInt() ?? 0,
              )
          ]);

  ChatThread _thread(String id, Map<String, dynamic> m) => ChatThread(
        reg: id,
        name: (m['name'] ?? '').toString(),
        lastText: (m['lastText'] ?? '').toString(),
        lastFrom: (m['lastFrom'] ?? '').toString(),
        lastAt: (m['lastAt'] as num?)?.toInt() ?? 0,
      );

  @override
  Future<ChatThread?> thread(String code, String reg) async {
    final d = await _t(code, reg).get();
    return d.exists ? _thread(d.id, d.data()!) : null;
  }

  @override
  Future<List<ChatThread>> threads(String code) async {
    final q = await FirebaseFirestore.instance.collection('portals').doc(code.trim()).collection('threads').get();
    final out = [for (final d in q.docs) _thread(d.id, d.data())]..sort((a, b) => b.lastAt.compareTo(a.lastAt));
    return out;
  }

  @override
  Future<void> send(String code, String reg, String name, String text, {required bool fromTeacher}) async {
    final t = text.trim();
    if (t.isEmpty || t.length > kChatMaxLen) throw ArgumentError('bad message');
    final now = DateTime.now().millisecondsSinceEpoch;
    final from = fromTeacher ? 't' : 's';
    final ref = _t(code, reg);
    final b = FirebaseFirestore.instance.batch();
    b.set(ref.collection('msgs').doc(), {'from': from, 'text': t, 'at': now});
    b.set(ref, {
      'name': name.length > 120 ? name.substring(0, 120) : name,
      'lastText': t.length > 120 ? t.substring(0, 120) : t,
      'lastAt': now,
      'lastFrom': from,
    });
    await b.commit();
  }
}

/// In-memory chat used by tests and screenshot renders.
class MemoryChat implements ChatSource {
  final Map<String, List<ChatMsg>> _m = {};
  final Map<String, String> _names = {};
  final _c = StreamController<void>.broadcast();
  String _k(String code, String reg) => '$code/$reg';

  void seed(String code, String reg, String name, List<ChatMsg> msgs) {
    _m[_k(code, reg)] = [...msgs];
    _names[_k(code, reg)] = name;
  }

  @override
  Stream<List<ChatMsg>> messages(String code, String reg) async* {
    yield List.of(_m[_k(code, reg)] ?? const []);
    await for (final _ in _c.stream) {
      yield List.of(_m[_k(code, reg)] ?? const []);
    }
  }

  @override
  Future<ChatThread?> thread(String code, String reg) async {
    final l = _m[_k(code, reg)];
    if (l == null || l.isEmpty) return null;
    return ChatThread(reg: reg, name: _names[_k(code, reg)] ?? '', lastText: l.last.text, lastFrom: l.last.from, lastAt: l.last.at);
  }

  @override
  Future<List<ChatThread>> threads(String code) async {
    final out = <ChatThread>[];
    for (final k in _m.keys.where((k) => k.startsWith('$code/'))) {
      final t = await thread(code, k.substring(code.length + 1));
      if (t != null) out.add(t);
    }
    out.sort((a, b) => b.lastAt.compareTo(a.lastAt));
    return out;
  }

  @override
  Future<void> send(String code, String reg, String name, String text, {required bool fromTeacher}) async {
    final t = text.trim();
    if (t.isEmpty || t.length > kChatMaxLen) throw ArgumentError('bad message');
    (_m[_k(code, reg)] ??= []).add(ChatMsg(from: fromTeacher ? 't' : 's', text: t, at: DateTime.now().millisecondsSinceEpoch));
    _names[_k(code, reg)] = name;
    _c.add(null);
  }
}

/// The chat backend. Tests replace it.
ChatSource chatSource = kUseSupabase ? SupabaseChat() : FirestoreChat();
