import 'package:material_ui/material_ui.dart';

import '../failure_text.dart';
import '../module_owners.dart';
import '../theme.dart';
import '../widgets.dart';

/// Who teaches what. The manager sees every module with its teacher beside it,
/// taps one and picks the teacher from the approved accounts, and sees which
/// teachers have no module at all — which is the question a new sign-up asks.
class ModuleOwnersScreen extends StatefulWidget {
  const ModuleOwnersScreen({super.key});

  @override
  State<ModuleOwnersScreen> createState() => _ModuleOwnersScreenState();
}

class _ModuleOwnersScreenState extends State<ModuleOwnersScreen> {
  final _api = ownersApi();
  List<OwnedModule> _mods = const [];
  List<TeacherOption> _teachers = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final mods = await _api.modules();
      final teachers = await _api.teachers();
      if (!mounted) return;
      setState(() {
        _mods = mods;
        _teachers = teachers;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = failureText(e, what: 'تعذر تحميل المقاييس');
        _loading = false;
      });
    }
  }

  Future<void> _pick(OwnedModule m) async {
    final chosen = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(m.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              const SizedBox(height: 2),
              Text('اختر الأستاذ الذي يدرّس هذا المقياس',
                  style: TextStyle(fontSize: 12, color: AppColors.muted)),
            ]),
          ),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final t in _teachers)
                  ListTile(
                    leading: Icon(t.id == m.teacherId ? Icons.check_circle : Icons.person_outline,
                        color: t.id == m.teacherId ? AppColors.good : AppColors.primary),
                    title: Text(t.name),
                    subtitle: Text(t.email, style: TextStyle(fontSize: 11.5, color: AppColors.muted)),
                    onTap: () => Navigator.pop(c, t.id),
                  ),
              ],
            ),
          ),
        ]),
      ),
    );
    if (chosen == null || !mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('تأكيد'),
        content: Text('يُربط «${m.name}» بالأستاذ '
            '${_teachers.firstWhere((t) => t.id == chosen, orElse: () => const TeacherOption(id: '', name: '')).name}؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('ربط')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _api.assign(m.id, chosen);
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم الربط.')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(failureText(e, what: 'لم يتم الربط'))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final free = [
      for (final t in _teachers)
        if (!_mods.any((m) => m.teacherId == t.id)) t
    ];
    return Scaffold(
      appBar: AppBar(
        title: const Text('أستاذ كل مقياس'),
        actions: [IconButton(tooltip: 'تحديث', icon: const Icon(Icons.refresh), onPressed: _load)],
      ),
      body: _loading
          ? const LoadingList()
          : _error != null
              ? EmptyState(icon: Icons.wifi_off_outlined, text: _error!)
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                  children: [
                    for (final m in _mods) _moduleTile(m),
                    if (free.isNotEmpty) ...[
                      const SizedBox(height: 18),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                        child: Text('أساتذة بلا مقياس',
                            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: AppColors.muted)),
                      ),
                      for (final t in free)
                        Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                          decoration: BoxDecoration(color: AppColors.soft, borderRadius: BorderRadius.circular(14)),
                          child: Row(children: [
                            Icon(Icons.person_outline, size: 16, color: AppColors.primary),
                            const SizedBox(width: 8),
                            Expanded(child: Text(t.name, style: const TextStyle(fontSize: 13))),
                            Text(t.email, style: TextStyle(fontSize: 10.5, color: AppColors.muted)),
                          ]),
                        ),
                    ],
                  ],
                ),
    );
  }

  Widget _moduleTile(OwnedModule m) => InkWell(
        onTap: () => _pick(m),
        borderRadius: BorderRadius.circular(16),
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(18),
            boxShadow: AppColors.cardShadow,
          ),
          child: Row(children: [
            Icon(Icons.menu_book_outlined, size: 18, color: m.orphan ? AppColors.warn : AppColors.primary),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(m.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                const SizedBox(height: 2),
                Text(
                  m.orphan ? 'بلا أستاذ' : m.teacherName,
                  style: TextStyle(fontSize: 11.5, color: m.orphan ? AppColors.warn : AppColors.muted),
                ),
              ]),
            ),
            Icon(Icons.chevron_left, size: 18, color: AppColors.muted),
          ]),
        ),
      );
}
