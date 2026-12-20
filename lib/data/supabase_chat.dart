import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../chat.dart';

/// The student's thread with his module's teacher, on Supabase.
class SupabaseChat implements ChatSource {
  SupabaseChat({SupabaseClient? client}) : sb = client ?? Supabase.instance.client;

  final SupabaseClient sb;
  final Map<String, String> _mid = {};

  Future<String> _moduleId(String code) async {
    final c = code.trim();
    if (_mid.containsKey(c)) return _mid[c]!;
    final r = await sb.from('modules').select('id').eq('portal_code', c).maybeSingle();
    final id = (r?['id'] ?? '').toString();
    if (id.isNotEmpty) _mid[c] = id;
    return id;
  }

  int _ms(Object? v) =>
      DateTime.tryParse(v?.toString() ?? '')?.millisecondsSinceEpoch ?? 0;

  @override
  Stream<List<ChatMsg>> messages(String code, String reg) {
    Timer? t;
    late StreamController<List<ChatMsg>> ctl;
    Future<void> tick() async {
      try {
        final mid = await _moduleId(code);
        if (mid.isEmpty) {
          if (!ctl.isClosed) ctl.add(const []);
          return;
        }
        final rows = await sb
            .from('chat_msgs')
            .select('from_role, body, at')
            .eq('module_id', mid)
            .eq('reg', reg.trim())
            .order('at');
        if (!ctl.isClosed) {
          ctl.add([
            for (final r in rows)
              ChatMsg(
                from: (r['from_role'] ?? 's').toString(),
                text: (r['body'] ?? '').toString(),
                at: _ms(r['at']),
              )
          ]);
        }
      } catch (e) {
        if (!ctl.isClosed) ctl.addError(e);
      }
    }

    ctl = StreamController<List<ChatMsg>>(
      onListen: () {
        tick();
        t = Timer.periodic(const Duration(seconds: 8), (_) => tick());
      },
      onCancel: () => t?.cancel(),
    );
    return ctl.stream;
  }

  ChatThread _thread(String reg, Map<String, dynamic> m) => ChatThread(
        reg: reg,
        name: (m['name'] ?? '').toString(),
        lastText: (m['last_text'] ?? '').toString(),
        lastFrom: (m['last_from'] ?? '').toString(),
        lastAt: _ms(m['last_at']),
      );

  @override
  Future<ChatThread?> thread(String code, String reg) async {
    final mid = await _moduleId(code);
    if (mid.isEmpty) return null;
    final r = await sb
        .from('chat_threads')
        .select()
        .eq('module_id', mid)
        .eq('reg', reg.trim())
        .maybeSingle();
    return r == null ? null : _thread(reg.trim(), r);
  }

  @override
  Future<List<ChatThread>> threads(String code) async {
    final mid = await _moduleId(code);
    if (mid.isEmpty) return const [];
    final rows = await sb
        .from('chat_threads')
        .select()
        .eq('module_id', mid)
        .order('last_at', ascending: false);
    return [for (final r in rows) _thread((r['reg'] ?? '').toString(), r)];
  }

  @override
  Future<void> send(String code, String reg, String name, String text,
      {required bool fromTeacher}) async {
    final t = text.trim();
    if (t.isEmpty || t.length > kChatMaxLen) throw ArgumentError('bad message');
    final mid = await _moduleId(code);
    if (mid.isEmpty) throw StateError('no-module');
    final now = DateTime.now().toUtc().toIso8601String();
    final from = fromTeacher ? 't' : 's';
    await sb.from('chat_msgs').insert({
      'module_id': mid,
      'reg': reg.trim(),
      'from_role': from,
      'body': t,
      'at': now,
    });
    await sb.from('chat_threads').upsert({
      'module_id': mid,
      'reg': reg.trim(),
      'name': name.length > 120 ? name.substring(0, 120) : name,
      'last_text': t.length > 120 ? t.substring(0, 120) : t,
      'last_at': now,
      'last_from': from,
    }, onConflict: 'module_id,reg');
  }
}
