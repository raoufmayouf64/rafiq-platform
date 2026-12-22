import 'data/fs_features.dart';
import 'data/sb.dart';

/// One exam sitting: a date, a time, a room, and which فوج sits it.
///
/// The teacher sets it from his own module and nobody approves it; the manager
/// can read every exam and change none of them.
class Exam {
  const Exam({
    this.id = '',
    this.group = '',
    required this.date,
    required this.start,
    this.minutes = 90,
    this.room = '',
    this.note = '',
    this.moduleName = '',
  });

  final String id;

  /// Which فوج sits it. Empty means the whole module.
  final String group;
  final DateTime date;

  /// «HH:MM» in the device's own clock.
  final String start;
  final int minutes;
  final String room;
  final String note;

  /// Filled only when a list spans several modules, which is the manager's
  /// view: his own screen never needs to say which module he is in.
  final String moduleName;

  Exam copyWith({String? group, DateTime? date, String? start, int? minutes, String? room, String? note}) => Exam(
        id: id,
        group: group ?? this.group,
        date: date ?? this.date,
        start: start ?? this.start,
        minutes: minutes ?? this.minutes,
        room: room ?? this.room,
        note: note ?? this.note,
      );

  /// The moment it starts, for sorting and for «بعد ثلاثة أيام».
  DateTime get at {
    final parts = start.split(':');
    final h = int.tryParse(parts.isNotEmpty ? parts[0] : '') ?? 0;
    final m = int.tryParse(parts.length > 1 ? parts[1] : '') ?? 0;
    return DateTime(date.year, date.month, date.day, h, m);
  }

  DateTime get endsAt => at.add(Duration(minutes: minutes));

  String get dateText =>
      '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';

  String get timeText {
    final h = at.hour.toString().padLeft(2, '0');
    final m = at.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  static Exam fromRow(Map<String, dynamic> r) => Exam(
        moduleName: r['modules'] is Map ? ((r['modules'] as Map)['name'] ?? '').toString() : '',
        id: (r['id'] ?? '').toString(),
        group: (r['group_name'] ?? '').toString(),
        date: DateTime.tryParse((r['exam_date'] ?? '').toString()) ?? DateTime.now(),
        start: ((r['start_time'] ?? '') as String).split(':').take(2).join(':'),
        minutes: (r['minutes'] as num?)?.toInt() ?? 90,
        room: (r['room'] ?? '').toString(),
        note: (r['note'] ?? '').toString(),
      );

  Map<String, dynamic> toRow(String moduleId, String uid) => {
        'module_id': moduleId,
        'group_name': group,
        'exam_date': '${date.year.toString().padLeft(4, '0')}-'
            '${date.month.toString().padLeft(2, '0')}-'
            '${date.day.toString().padLeft(2, '0')}',
        'start_time': '$start:00',
        'minutes': minutes,
        'room': room,
        'note': note,
        'created_by': uid,
      };
}

/// Where the exams live. Supabase holds them; without it they live for the
/// session, which is honest for a build whose backend is the new one.
abstract class ExamsApi {
  Future<List<Exam>> list(String portalCode);
  Future<void> save(String portalCode, Exam e);
  Future<void> remove(Exam e);
  Future<List<Exam>> all();
}

/// A test, or a preview, can hand in its own store instead of the real one.
ExamsApi Function()? examsApiOverride;

ExamsApi examsApi() => examsApiOverride?.call() ?? (kUseSupabase ? _SbExams() : FsExams());

class _SbExams implements ExamsApi {
  Future<String?> _moduleId(String portalCode) async {
    final code = portalCode.trim();
    if (code.isEmpty) return null;
    final r = await sb.from('modules').select('id').eq('portal_code', code).maybeSingle();
    return r == null ? null : (r['id'] ?? '').toString();
  }

  @override
  Future<List<Exam>> list(String portalCode) async {
    final mid = await _moduleId(portalCode);
    if (mid == null) return const [];
    final rows = await sb.from('exams').select().eq('module_id', mid).order('exam_date').order('start_time');
    return [for (final r in rows) Exam.fromRow(r)];
  }

  @override
  Future<void> save(String portalCode, Exam e) async {
    final mid = await _moduleId(portalCode);
    if (mid == null) throw StateError('no module');
    final uid = sb.auth.currentUser?.id ?? '';
    if (uid.isEmpty) throw StateError('not signed in');
    if (e.id.isEmpty) {
      await sb.from('exams').insert(e.toRow(mid, uid));
    } else {
      final row = e.toRow(mid, uid)..remove('created_by');
      await sb.from('exams').update(row).eq('id', e.id);
    }
  }

  @override
  Future<void> remove(Exam e) async {
    if (e.id.isEmpty) return;
    await sb.from('exams').delete().eq('id', e.id);
  }

  @override
  Future<List<Exam>> all() async {
    final rows = await sb.from('exams').select('*, modules(name)').order('exam_date').order('start_time');
    return [for (final r in rows) Exam.fromRow(r)];
  }
}

/// The session-only store: what a test or a build without the new backend
/// keeps, so the screen still works instead of lying about a saved exam.
class MemoryExams implements ExamsApi {
  static final _byCode = <String, List<Exam>>{};
  static var _seq = 0;

  @override
  Future<List<Exam>> list(String portalCode) async =>
      [...(_byCode[portalCode] ?? const <Exam>[])]..sort((a, b) => a.at.compareTo(b.at));

  @override
  Future<void> save(String portalCode, Exam e) async {
    final list = _byCode.putIfAbsent(portalCode, () => []);
    final withId = Exam(
      id: e.id.isEmpty ? 'mem-${++_seq}' : e.id,
      group: e.group,
      date: e.date,
      start: e.start,
      minutes: e.minutes,
      room: e.room,
      note: e.note,
    );
    final i = list.indexWhere((x) => x.id == withId.id);
    if (i >= 0) {
      list[i] = withId;
    } else {
      list.add(withId);
    }
  }

  @override
  Future<void> remove(Exam e) async {
    _byCode[e.id.isEmpty ? '' : _keyOf(e)]?.removeWhere((x) => x.id == e.id);
  }

  String _keyOf(Exam e) {
    for (final entry in _byCode.entries) {
      if (entry.value.any((x) => x.id == e.id)) return entry.key;
    }
    return '';
  }

  @override
  Future<List<Exam>> all() async => [for (final l in _byCode.values) ...l];
}
