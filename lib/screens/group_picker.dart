import 'package:material_ui/material_ui.dart';

import '../assignments.dart';
import '../theme.dart';
import '../widgets.dart';

/// Picks the groups a teacher takes in one module for one academic year.
///
/// He picks from the platform's list or types a group, and the app tells him
/// before he saves which of them already belong to another teacher of the same
/// module - the refusal itself lives in the security rules, this only says it
/// in words he can act on.
class GroupPicker extends StatefulWidget {
  final List<String> options;
  final List<String> initial;
  final Future<List<TakenGroup>> Function() loadTaken;
  final Future<GroupClaim> Function(List<String> groups) save;
  final ValueChanged<List<String>>? onSaved;
  final bool compact;

  const GroupPicker({
    super.key,
    required this.loadTaken,
    required this.save,
    this.options = const [],
    this.initial = const [],
    this.onSaved,
    this.compact = false,
  });

  @override
  State<GroupPicker> createState() => _GroupPickerState();
}

class _GroupPickerState extends State<GroupPicker> {
  late final List<String> picked = List.of(widget.initial);
  List<TakenGroup> taken = const [];
  bool loading = true;
  bool busy = false;
  final add = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    add.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final t = await widget.loadTaken();
      if (mounted) setState(() { taken = t; loading = false; });
    } catch (_) {
      if (mounted) setState(() => loading = false);
    }
  }

  TakenGroup? _takenOf(String g) {
    final k = canonicalGroup(g);
    for (final t in taken) {
      if (t.groupKey == k) return t;
    }
    return null;
  }

  void _toggle(String g) {
    final k = canonicalGroup(g);
    if (_takenOf(g) != null) return;
    setState(() {
      final at = picked.indexWhere((e) => canonicalGroup(e) == k);
      if (at >= 0) {
        picked.removeAt(at);
      } else {
        picked.add(g.trim());
      }
    });
  }

  void _addTyped() {
    final v = add.text.trim();
    if (v.isEmpty) return;
    add.clear();
    _toggle(v);
  }

  Future<void> _save() async {
    setState(() => busy = true);
    try {
      final r = await widget.save(picked);
      if (!mounted) return;
      setState(() {
        busy = false;
        taken = [...taken, ...r.taken];
      });
      widget.onSaved?.call(r.mine);
      if (r.taken.isEmpty) {
        toast(context, r.mine.isEmpty ? 'لم تختر أي فوج' : 'حُفظت أفواجك: ${r.mine.join('، ')}');
      } else {
        final t = r.taken.first;
        toast(context, 'الفوج ${t.groupKey} مأخوذ في هذا المقياس من أستاذ آخر${t.teacherName.isEmpty ? '' : ' (${t.teacherName})'}.');
      }
    } catch (_) {
      if (mounted) {
        setState(() => busy = false);
        toast(context, 'تعذّر الحفظ. تأكد من الاتصال وحاول مجدداً.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final all = <String>[...widget.options];
    for (final g in picked) {
      if (!all.any((e) => canonicalGroup(e) == canonicalGroup(g))) all.add(g);
    }
    for (final t in taken) {
      if (!all.any((e) => canonicalGroup(e) == t.groupKey)) all.add(t.groupKey);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('الأفواج التي تدرّسها في هذا المقياس', style: TextStyle(fontWeight: FontWeight.w800, fontSize: widget.compact ? 14 : 15)),
      const SizedBox(height: 4),
      Text('اختر أفواجك. الفوج الواحد لا يكون لأستاذين في نفس المقياس والسنة.',
          style: TextStyle(color: AppColors.muted, fontSize: 12)),
      const SizedBox(height: 10),
      if (loading)
        const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2.2)))
      else
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final g in all)
            _chip(g),
        ]),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(
          child: TextField(
            controller: add,
            decoration: const InputDecoration(labelText: 'فوج آخر', hintText: 'مثال: 4'),
            onSubmitted: (_) => _addTyped(),
          ),
        ),
        const SizedBox(width: 8),
        OutlinedButton(onPressed: _addTyped, child: const Text('إضافة')),
      ]),
      const SizedBox(height: 10),
      if (taken.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            'مأخوذ من أستاذ آخر: ${taken.map((t) => 'الفوج ${t.groupKey}${t.teacherName.isEmpty ? '' : ' (${t.teacherName})'}').join('، ')}',
            style: TextStyle(color: AppColors.bad, fontSize: 12, fontWeight: FontWeight.w700),
          ),
        ),
      FilledButton(
        onPressed: busy ? null : _save,
        style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 13), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13))),
        child: Text(busy ? 'جارٍ الحفظ...' : 'حفظ الأفواج'),
      ),
    ]);
  }

  Widget _chip(String g) {
    final t = _takenOf(g);
    final on = picked.any((e) => canonicalGroup(e) == canonicalGroup(g));
    final label = t != null ? 'الفوج ${t.groupKey} · مأخوذ' : 'الفوج ${g.trim()}';
    return FilterChip(
      selected: on,
      label: Text(label, style: TextStyle(fontSize: 12.5, color: t != null ? AppColors.muted : null)),
      onSelected: t != null ? null : (_) => _toggle(g),
      showCheckmark: false,
    );
  }
}

/// Publishing with no groups picked means every student of that specialty and
/// year sees the module. That is a real choice, so it is asked out loud instead
/// of happening quietly. True means go ahead.
Future<bool> confirmPublishToEveryone(BuildContext context) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('ستنشر للجميع'),
      content: const Text(
          'لم تختر أي فوج لهذا المقياس. سيظهر لكل طلبة هذا التخصص وهذه السنة، لا لأفواج بعينها. اختر أفواجك أولاً إن كنت تريد قصره عليهم.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('نشر للجميع')),
      ],
    ),
  );
  return ok ?? false;
}
