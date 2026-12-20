import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../reports.dart';
import '../update_check.dart';

/// Problem reports, on Supabase: anyone signed in writes his own, the admin
/// reads the queue.
class SupabaseReports implements ReportsSource {
  SupabaseReports({SupabaseClient? client}) : sb = client ?? Supabase.instance.client;

  final SupabaseClient sb;

  @override
  Future<void> send({required String text, required String name, required String role}) async {
    final body = text.trim();
    if (body.isEmpty) return;
    await sb.from('reports').insert({
      'author_id': sb.auth.currentUser?.id,
      'body': body,
      'name': name.trim(),
      'role': role,
      'build': kBuildNumber,
      'version': kVersionName,
      'read': false,
    });
  }

  ProblemReport _of(Map<String, dynamic> r) => ProblemReport(
        id: r['id'].toString(),
        text: (r['body'] ?? '').toString(),
        name: (r['name'] ?? '').toString(),
        role: (r['role'] ?? '').toString(),
        uid: (r['author_id'] ?? '').toString(),
        version: (r['version'] ?? '').toString(),
        build: (r['build'] as num?)?.toInt() ?? 0,
        at: DateTime.tryParse((r['at'] ?? '').toString())?.toLocal(),
        read: r['read'] == true,
      );

  @override
  Stream<List<ProblemReport>> watch() {
    Timer? t;
    late StreamController<List<ProblemReport>> ctl;
    Future<void> tick() async {
      try {
        final rows = await sb
            .from('reports')
            .select()
            .order('at', ascending: false)
            .limit(300);
        if (!ctl.isClosed) ctl.add([for (final r in rows) _of(r)]);
      } catch (e) {
        if (!ctl.isClosed) ctl.addError(e);
      }
    }

    ctl = StreamController<List<ProblemReport>>(
      onListen: () {
        tick();
        t = Timer.periodic(const Duration(seconds: 20), (_) => tick());
      },
      onCancel: () => t?.cancel(),
    );
    return ctl.stream;
  }

  @override
  Future<void> markRead(String id) async {
    await sb.from('reports').update({'read': true}).eq('id', id);
  }
}
