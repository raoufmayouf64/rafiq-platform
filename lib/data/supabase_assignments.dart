import 'package:supabase_flutter/supabase_flutter.dart';

import '../assignments.dart';
import '../models.dart';

/// Which teacher holds which group, on Supabase. The key is the module as the
/// department sees it, so two teachers of the same specialty and year cannot
/// both take «فوج 1».
class SupabaseAssignmentService implements AssignmentService {
  SupabaseAssignmentService({SupabaseClient? client})
      : sb = client ?? Supabase.instance.client;

  final SupabaseClient sb;

  /// The section key: the specialty and year, not one teacher's own module row.
  Future<String> _sectionOf(String code) async {
    final m = await sb
        .from('modules')
        .select('specialty, level, specialty_id')
        .eq('portal_code', code.trim())
        .maybeSingle();
    if (m == null) return '';
    final id = (m['specialty_id'] ?? '').toString();
    if (id.isNotEmpty) return id;
    return '${Student.matchKey((m['specialty'] ?? '').toString())}|${Student.yearKey((m['level'] ?? '').toString())}';
  }

  @override
  Future<List<TakenGroup>> takenGroups(String moduleId, String yearKey) async {
    final section = await _sectionOf(moduleId);
    if (section.isEmpty) return const [];
    final rows = await sb
        .from('section_locks')
        .select('group_key, teacher_id')
        .eq('section_key', section);
    final out = <TakenGroup>[];
    for (final r in rows) {
      out.add(TakenGroup(
        (r['group_key'] ?? '').toString(),
        await _name((r['teacher_id'] ?? '').toString()),
      ));
    }
    return out;
  }

  Future<String> _name(String uid) async {
    if (uid.isEmpty) return '';
    try {
      final p = await sb.from('profiles').select('first_name, last_name').eq('id', uid).maybeSingle();
      if (p == null) return '';
      return '${p['first_name'] ?? ''} ${p['last_name'] ?? ''}'.trim();
    } catch (_) {
      return '';
    }
  }

  @override
  Future<GroupClaim> claimGroups({
    required String moduleId,
    required String moduleName,
    required String specialty,
    required String year,
    required String portalCode,
    required String teacherUid,
    required List<String> groups,
  }) async {
    final section = await _sectionOf(portalCode);
    if (section.isEmpty) return GroupClaim(mine: groups);
    final mid = await sb.from('modules').select('id').eq('portal_code', portalCode.trim()).maybeSingle();
    final mine = <String>[];
    final taken = <TakenGroup>[];
    for (final g in groups) {
      final key = canonicalGroup(g);
      if (key.isEmpty) continue;
      try {
        await sb.from('section_locks').insert({
          'section_key': section,
          'group_key': key,
          'teacher_id': teacherUid,
          'module_id': mid?['id'],
        });
        mine.add(g.trim());
      } on PostgrestException catch (e) {
        // A duplicate means someone else holds it; anything else is a real
        // failure and is never reported as a colleague's name.
        if (e.code != '23505') rethrow;
        final held = await sb
            .from('section_locks')
            .select('teacher_id')
            .eq('section_key', section)
            .eq('group_key', key)
            .maybeSingle();
        taken.add(TakenGroup(key, await _name((held?['teacher_id'] ?? '').toString())));
      }
    }
    final id = mid?['id'];
    if (mine.isNotEmpty && id != null) {
      await sb.from('module_groups').delete().eq('module_id', id);
      await sb.from('module_groups').insert([
        for (final g in mine) {'module_id': id, 'group_name': g}
      ]);
    }
    return GroupClaim(mine: mine, taken: taken);
  }

  @override
  Future<List<String>> myGroups(String moduleId, String yearKey, String teacherUid) async {
    try {
      final section = await _sectionOf(moduleId);
      if (section.isEmpty) return const [];
      final rows = await sb
          .from('section_locks')
          .select('group_key')
          .eq('section_key', section)
          .eq('teacher_id', teacherUid);
      return [for (final r in rows) (r['group_key'] ?? '').toString()];
    } catch (_) {
      return const [];
    }
  }
}
