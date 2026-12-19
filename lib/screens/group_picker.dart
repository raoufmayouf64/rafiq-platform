import 'package:material_ui/material_ui.dart';

import '../assignments.dart';
import '../design_system.dart';

/// Picks the groups a teacher takes in one module for one academic year.
///
/// He types the groups he teaches; nothing is offered to him from the
/// platform's list. When a name he types already belongs to another teacher of
/// the same module, the app says so in words he can act on - the refusal
/// itself lives in the security rules.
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
        DsSnack.show(context, r.mine.isEmpty ? 'لم تختر أي فوج' : 'حُفظت أفواجك: ${r.mine.join('، ')}');
      } else {
        final t = r.taken.first;
        DsSnack.show(context, '«${groupDisplayLabel(t.groupKey)}» مأخوذ في هذا المقياس من أستاذ آخر${t.teacherName.isEmpty ? '' : ' (${t.teacherName})'}.', error: true);
      }
    } catch (_) {
      if (mounted) {
        setState(() => busy = false);
        DsSnack.show(context, 'تعذّر الحفظ. تأكد من الاتصال وحاول مجدداً.', error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // No suggestion chips: the only groups on this screen are the ones he
    // named himself. The platform's list and the groups other teachers hold
    // are not offered as choices any more.
    final all = <String>[...picked];
    final compact = widget.compact;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      DsHead(
        icon: Icons.groups_2_outlined,
        title: 'الأفواج التي تدرّسها في هذا المقياس',
        subtitle: 'اكتب اسم فوجك في الحقل ثم اضغط الإضافة. لا قائمة أسماء مفروضة عليك.',
        pill: 'مختارة ${picked.length}',
      ),
      SizedBox(height: compact ? Ds.s3 : Ds.s4),
      if (loading)
        const DsLoading(lines: 2)
      else
        Wrap(spacing: 9, runSpacing: 9, children: [
          for (final g in all) _chip(g, compact),
        ]),
      SizedBox(height: compact ? Ds.s3 : Ds.s4),
      DsAddRow(controller: add, hint: 'اكتب اسم فوج جديد', onSubmit: _addTyped),
      SizedBox(height: compact ? 8 : 10),
      DsInfoRow('سمِّ الأفواج كما تسمّيها أنت: «فوج 1»، «مجموعة أ»، «فوج النخبة». الاسم يُحفظ كما كتبته ويظهر في الطلبة والحضور والبحوث.',
          icon: Icons.edit_outlined),
      if (taken.isNotEmpty) ...[
        SizedBox(height: compact ? 10 : 14),
        DsInfoRow('مأخوذ من أستاذ آخر: ${taken.map((t) => '${groupDisplayLabel(t.groupKey)}${t.teacherName.isEmpty ? '' : ' (${t.teacherName})'}').join('، ')}'),
      ],
      SizedBox(height: compact ? Ds.s3 : 18),
      DsPrimary(label: 'حفظ الأفواج', busy: busy, onPressed: busy ? null : _save, icon: Icons.check),
    ]);
  }

  Widget _chip(String g, bool compact) {
    final on = picked.any((e) => canonicalGroup(e) == canonicalGroup(g));
    return DsChoiceChip(
      label: groupDisplayLabel(g),
      selected: on,
      compact: compact,
      onTap: () => _toggle(g),
    );
  }
}

/// Publishing with no groups picked means every student of that specialty and
/// year sees the module. That is a real choice, so it is asked out loud instead
/// of happening quietly. True means go ahead.
Future<bool> confirmPublishToEveryone(BuildContext context) async {
  final ok = await DsDialog.show(
    context,
    icon: Icons.campaign_outlined,
    tint: const Color(0xFFD98324),
    title: 'ستنشر للجميع',
    body: 'لم تختر أي فوج لهذا المقياس. سيظهر لكل طلبة هذا التخصص وهذه السنة، لا لأفواج بعينها. اختر أفواجك أولاً إن كنت تريد قصره عليهم.',
    confirm: 'نشر للجميع',
  );
  return ok;
}
