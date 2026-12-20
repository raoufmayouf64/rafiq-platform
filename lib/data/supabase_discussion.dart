import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../discussion.dart';

/// The module's shared room, on Supabase: one thread row per module and its
/// messages. Membership is the approved join request, so joining is the roster.
class SupabaseDiscussion implements DiscussionSource {
  SupabaseDiscussion({SupabaseClient? client}) : sb = client ?? Supabase.instance.client;

  final SupabaseClient sb;
  final Map<String, String> _rooms = {};

  Future<String> _room(String code) async {
    final c = code.trim();
    if (_rooms.containsKey(c)) return _rooms[c]!;
    final m = await sb.from('modules').select('id').eq('portal_code', c).maybeSingle();
    final mid = (m?['id'] ?? '').toString();
    if (mid.isEmpty) return '';
    final existing = await sb
        .from('threads')
        .select('id')
        .eq('module_id', mid)
        .order('at')
        .limit(1);
    var id = existing.isEmpty ? '' : existing.first['id'].toString();
    if (id.isEmpty) {
      final made = await sb
          .from('threads')
          .insert({'module_id': mid, 'title': ''})
          .select('id')
          .single();
      id = made['id'].toString();
    }
    _rooms[c] = id;
    return id;
  }

  @override
  Stream<List<DiscussionMsg>> watch(String code) {
    Timer? t;
    late StreamController<List<DiscussionMsg>> ctl;
    Future<void> tick() async {
      try {
        final room = await _room(code);
        if (room.isEmpty) {
          if (!ctl.isClosed) ctl.add(const []);
          return;
        }
        final rows = await sb
            .from('messages')
            .select('author_id, body, at, profiles(first_name, last_name, role)')
            .eq('thread_id', room)
            .order('at')
            .limit(300);
        if (!ctl.isClosed) {
          ctl.add([
            for (final r in rows)
              DiscussionMsg(
                from: r['profiles'] is Map && (r['profiles']['role'] == 'teacher') ? 't' : 's',
                uid: (r['author_id'] ?? '').toString(),
                name: r['profiles'] is Map
                    ? '${r['profiles']['first_name'] ?? ''} ${r['profiles']['last_name'] ?? ''}'.trim()
                    : '',
                text: (r['body'] ?? '').toString(),
                at: DateTime.tryParse((r['at'] ?? '').toString())?.millisecondsSinceEpoch ?? 0,
              )
          ]);
        }
      } catch (e) {
        if (!ctl.isClosed) ctl.addError(e);
      }
    }

    ctl = StreamController<List<DiscussionMsg>>(
      onListen: () {
        tick();
        t = Timer.periodic(const Duration(seconds: 8), (_) => tick());
      },
      onCancel: () => t?.cancel(),
    );
    return ctl.stream;
  }

  @override
  Future<void> send(String code, String text,
      {required bool asTeacher, required String uid, required String name}) async {
    final t = text.trim();
    if (t.isEmpty || t.length > kSpaceMaxLen) throw ArgumentError('bad message');
    final room = await _room(code);
    if (room.isEmpty) throw StateError('no-module');
    await sb.from('messages').insert({
      'thread_id': room,
      'author_id': uid,
      'body': t,
    });
  }

  /// Nothing to write: the roster is the membership, and the row is created on
  /// the first read.
  @override
  Future<void> join(String code, {required String uid, required String reg, required String name}) async {
    await _room(code);
  }
}
