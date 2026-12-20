import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../qr.dart';

/// Live attendance by code, on Supabase. The teacher's screen holds the token
/// in one row per module; the student's check-in goes through the check_in
/// function, which is the only thing that reads that row for him.
class SupabaseQr implements QrBackend {
  SupabaseQr({SupabaseClient? client}) : sb = client ?? Supabase.instance.client;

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

  @override
  Future<void> publish(String code, String sid, String token, String prev) async {
    final mid = await _moduleId(code);
    if (mid.isEmpty) return;
    await sb.from('module_live').upsert({
      'module_id': mid,
      'sid': sid,
      'token': token,
      'prev': prev,
      'at': DateTime.now().toUtc().toIso8601String(),
    }, onConflict: 'module_id');
  }

  @override
  Future<void> clear(String code) async {
    final mid = await _moduleId(code);
    if (mid.isEmpty) return;
    await sb.from('module_live').delete().eq('module_id', mid);
  }

  @override
  Stream<List<String>> checkins(String code, String sid) {
    Timer? t;
    late StreamController<List<String>> ctl;
    Future<void> tick() async {
      try {
        final mid = await _moduleId(code);
        if (mid.isEmpty) {
          if (!ctl.isClosed) ctl.add(const []);
          return;
        }
        final rows = await sb
            .from('checkins')
            .select('reg')
            .eq('module_id', mid)
            .eq('sid', sid);
        if (!ctl.isClosed) {
          ctl.add([for (final r in rows) (r['reg'] ?? '').toString()]);
        }
      } catch (e) {
        if (!ctl.isClosed) ctl.addError(e);
      }
    }

    ctl = StreamController<List<String>>(
      onListen: () {
        tick();
        t = Timer.periodic(const Duration(seconds: 5), (_) => tick());
      },
      onCancel: () => t?.cancel(),
    );
    return ctl.stream;
  }

  @override
  Future<void> checkIn(String code, String reg, String uid, String sid, String token) async {
    try {
      final ok = await sb.rpc('check_in', params: {
        'p_code': code.trim(),
        'p_sid': sid,
        'p_reg': reg.trim(),
        'p_token': token,
      });
      if (ok != true) throw CheckInDenied();
    } on PostgrestException {
      throw CheckInDenied();
    }
  }
}
