import 'data/fs_features.dart';
import 'data/sb.dart';

/// One line of the module's own history: what changed, on which student, by
/// whom, and when. The database writes these from triggers, so a change
/// cannot happen without a line, and nobody signed in can edit or delete one.
class ChangeEntry {
  const ChangeEntry({
    this.id = '',
    this.table = '',
    this.action = '',
    this.summary = '',
    this.moduleName = '',
    this.at,
  });

  final String id;
  final String table;
  final String action;
  final String summary;
  final String moduleName;
  final DateTime? at;

  static ChangeEntry fromRow(Map<String, dynamic> r) => ChangeEntry(
        id: (r['id'] ?? '').toString(),
        table: (r['table_name'] ?? '').toString(),
        action: (r['action'] ?? '').toString(),
        summary: (r['summary'] ?? '').toString(),
        moduleName: r['modules'] is Map ? ((r['modules'] as Map)['name'] ?? '').toString() : '',
        at: DateTime.tryParse((r['at'] ?? '').toString())?.toLocal(),
      );
}

abstract class ChangeLogApi {
  Future<List<ChangeEntry>> forModule(String portalCode);
  Future<List<ChangeEntry>> all();
}

ChangeLogApi Function()? changeLogApiOverride;

ChangeLogApi changeLogApi() => changeLogApiOverride?.call() ?? (kUseSupabase ? _SbLog() : FsLog());

class _SbLog implements ChangeLogApi {
  Future<String?> _moduleId(String portalCode) async {
    final code = portalCode.trim();
    if (code.isEmpty) return null;
    final r = await sb.from('modules').select('id').eq('portal_code', code).maybeSingle();
    return r == null ? null : (r['id'] ?? '').toString();
  }

  @override
  Future<List<ChangeEntry>> forModule(String portalCode) async {
    final mid = await _moduleId(portalCode);
    if (mid == null) return const [];
    final rows = await sb
        .from('change_log')
        .select()
        .eq('module_id', mid)
        .order('at', ascending: false)
        .limit(300);
    return [for (final r in rows) ChangeEntry.fromRow(r)];
  }

  @override
  Future<List<ChangeEntry>> all() async {
    final rows = await sb.from('change_log').select('*, modules(name)').order('at', ascending: false).limit(300);
    return [for (final r in rows) ChangeEntry.fromRow(r)];
  }
}

/// The session-only store, for a preview or a build without the new backend.
class MemoryLog implements ChangeLogApi {
  static final rows = <ChangeEntry>[];
  static var _seq = 0;

  static ChangeEntry add(String summary, {String table = 'grades', String action = 'update', String module = '', DateTime? at}) {
    final e = ChangeEntry(
      id: 'mem-${++_seq}',
      table: table,
      action: action,
      summary: summary,
      moduleName: module,
      at: at ?? DateTime.now(),
    );
    rows.insert(0, e);
    return e;
  }

  @override
  Future<List<ChangeEntry>> forModule(String portalCode) async => [...rows];

  @override
  Future<List<ChangeEntry>> all() async => [...rows];
}
