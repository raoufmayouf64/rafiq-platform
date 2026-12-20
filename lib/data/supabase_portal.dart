import 'package:supabase_flutter/supabase_flutter.dart' hide Session;

import '../auth_service.dart';
import '../models.dart';
import '../screens/portal.dart';
import '../structure.dart';

/// The student's side of a module, on Supabase: the cards he sees, the record
/// his teacher published, his join request, and his research file.
class SupabasePortalSource extends PortalSource {
  SupabasePortalSource({SupabaseClient? client}) : sb = client ?? Supabase.instance.client;

  final SupabaseClient sb;

  Future<String> _moduleId(String code) async {
    if (code.trim().isEmpty) return '';
    final r = await sb.from('modules').select('id').eq('portal_code', code.trim()).maybeSingle();
    return (r?['id'] ?? '').toString();
  }

  @override
  Future<List<ModuleCard>> cards(Account a) async {
    final structure = await StructureSource.load();
    List<Map<String, dynamic>> rows;
    try {
      rows = await sb.from('catalog').select().limit(300);
    } catch (_) {
      return const [];
    }
    final entries = [
      for (final r in rows)
        CatalogEntry(
          id: (r['id'] ?? '').toString(),
          module: (r['module'] ?? '').toString(),
          specialty: (r['specialty'] ?? '').toString(),
          year: (r['year'] ?? '').toString(),
          groups: [for (final g in (r['groups'] as List? ?? const [])) g.toString()],
          code: (r['code'] ?? '').toString(),
          facultyId: (r['faculty_id'] ?? '').toString(),
          departmentId: (r['department_id'] ?? '').toString(),
          specialtyId: (r['specialty_id'] ?? '').toString(),
        )
    ].where((e) => e.code.isNotEmpty).toList()
      ..sort((x, y) => x.module.compareTo(y.module));

    final regKey = Student.regKeyOf(a.bac);
    final uid = sb.auth.currentUser?.id ?? '';
    final out = <ModuleCard>[];
    for (final e in entries) {
      final mid = e.id;
      var research = '';
      var prof = '';
      var reason = '';
      var hasRecord = false;
      try {
        final r = await sb
            .from('portal_records')
            .select('doc')
            .eq('module_id', mid)
            .eq('reg_key', regKey)
            .maybeSingle();
        final doc = r?['doc'];
        if (doc is Map) {
          hasRecord = true;
          final info = doc['researchInfo'];
          if (info is Map && info['notified'] == true) {
            research = (info['title'] ?? '').toString().trim();
          }
          final pf = doc['prof'];
          if (pf is Map) {
            prof = [(pf['title'] ?? '').toString().trim(), (pf['name'] ?? '').toString().trim()]
                .where((x) => x.isNotEmpty)
                .join(' ');
          }
        }
      } catch (_) {}

      var reqState = CardState.none;
      if (uid.isNotEmpty) {
        try {
          final q = await sb
              .from('join_requests')
              .select('status, reason')
              .eq('module_id', mid)
              .eq('profile_id', uid)
              .maybeSingle();
          if (q != null) {
            if ((q['status'] ?? 'pending').toString() == 'rejected') {
              reqState = CardState.rejected;
              reason = (q['reason'] ?? '').toString();
            } else {
              reqState = CardState.pending;
            }
          }
        } catch (_) {}
      }
      final st = cardStateOf(hasRecord: hasRecord, request: reqState);
      final fits = _fits(e, a, structure);
      if (!showsModule(fits: fits, state: st)) continue;
      out.add(ModuleCard(e, st, matched: fits, research: research, prof: prof, reason: reason));
    }
    return dedupeCards(out);
  }

  /// Same specialty, and the same year when both sides have one. The tree's
  /// ids decide when both carry one, so two branches that share a name never
  /// merge; without ids the text decides, exactly as before.
  bool _fits(CatalogEntry e, Account a, UniStructure st) {
    if (e.specialtyId.isNotEmpty && a.specialtyId.isNotEmpty) {
      if (e.specialtyId != a.specialtyId) return false;
    } else {
      final sp = Student.matchKey(a.specialty);
      final byId = e.specialtyId.isNotEmpty && st.matchesText(e.specialtyId, a.specialty);
      if (!byId && (sp.isEmpty || Student.matchKey(e.specialty) != sp)) return false;
    }
    if (!Student.yearFits(a.year, e.year)) return false;
    final gk = Student.groupKey(a.group);
    if (gk.isEmpty || e.groups.isEmpty) return true;
    return e.groups.any((g) => Student.groupKey(g) == gk);
  }

  @override
  Future requestJoin(String code, String bac, String name,
      {String group = '', String first = '', String last = '', String specialty = '', String year = ''}) async {
    final mid = await _moduleId(code);
    final uid = sb.auth.currentUser?.id ?? '';
    if (mid.isEmpty || uid.isEmpty) return;
    await sb.from('join_requests').upsert({
      'module_id': mid,
      'profile_id': uid,
      'reg_no': Student.regKeyOf(bac),
      'full_name': name,
      'group_chosen': group,
      'status': 'pending',
    }, onConflict: 'module_id,profile_id');
  }

  @override
  Future<Submission?> submission(String code, String reg) async {
    final mid = await _moduleId(code);
    if (mid.isEmpty) return null;
    try {
      final r = await sb
          .from('submissions')
          .select('name, bytes, at')
          .eq('module_id', mid)
          .eq('reg_no', reg.trim())
          .maybeSingle();
      if (r == null) return null;
      return Submission(
        name: (r['name'] ?? '').toString(),
        bytes: (r['bytes'] as num?)?.toInt() ?? 0,
        at: DateTime.tryParse((r['at'] ?? '').toString())?.toLocal() ?? DateTime.now(),
      );
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> saveSubmission(String code, String reg, Submission s) async {
    final mid = await _moduleId(code);
    if (mid.isEmpty) return;
    final row = await sb
        .from('students')
        .select('id')
        .eq('module_id', mid)
        .eq('reg_no', reg.trim())
        .maybeSingle();
    await sb.from('submissions').upsert({
      'module_id': mid,
      'student_id': row?['id'],
      'reg_no': reg.trim(),
      'name': s.name,
      'bytes': s.bytes,
      'at': DateTime.now().toUtc().toIso8601String(),
    }, onConflict: 'assignment_id,student_id');
  }

  @override
  Future<PortalData?> fetch(String code, String regNo) async {
    final mid = await _moduleId(code);
    if (mid.isEmpty) return null;
    final key = Student.regKeyOf(regNo);

    String courseName = '';
    try {
      final c = await sb.from('catalog').select('module').eq('code', code.trim()).maybeSingle();
      courseName = (c?['module'] ?? '').toString();
    } catch (_) {}

    final anns = <Announcement>[];
    try {
      final rows = await sb
          .from('announcements')
          .select('title, body')
          .eq('module_id', mid)
          .order('at');
      for (final r in rows) {
        anns.add(Announcement((r['title'] ?? '').toString(), (r['body'] ?? '').toString()));
      }
    } catch (_) {}

    Map<String, dynamic>? doc;
    try {
      final r = await sb
          .from('portal_records')
          .select('doc')
          .eq('module_id', mid)
          .eq('reg_key', key)
          .maybeSingle();
      final d = r?['doc'];
      if (d is Map) doc = Map<String, dynamic>.from(d);
    } on PostgrestException {
      throw const PortalDenied();
    }
    if (doc != null) {
      return PortalData(course: courseName, announcements: anns, record: doc);
    }

    // A student who joined with the module code has no row in the teacher's
    // list. His approved request is the proof he is in the module, so it opens
    // with his name and registration and nothing filled in.
    final uid = sb.auth.currentUser?.id ?? '';
    if (uid.isEmpty) return null;
    final q = await sb
        .from('join_requests')
        .select('status, full_name, reg_no')
        .eq('module_id', mid)
        .eq('profile_id', uid)
        .maybeSingle();
    if (q == null || (q['status'] ?? '') != 'approved') return null;
    final claimed = (q['full_name'] ?? '').toString().trim();
    final parts = claimed.split(RegExp(r'\s+'));
    return PortalData(
      course: courseName,
      announcements: anns,
      record: {
        'firstName': parts.isEmpty ? claimed : parts.first,
        'lastName': parts.length > 1 ? parts.skip(1).join(' ') : '',
        'regNo': key,
        'joined': true,
      },
    );
  }
}
