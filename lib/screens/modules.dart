import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../auth_service.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import '../design_system.dart';
import 'research_mgmt.dart' show softCard;

/// One module row with a radio mark. Used in the drawer switcher.
class ModuleRow extends StatelessWidget {
  final ModuleInfo m;
  final bool current;
  final VoidCallback onTap;
  const ModuleRow({super.key, required this.m, required this.current, required this.onTap});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
                color: current ? AppColors.primary.withValues(alpha: 0.08) : AppColors.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: current ? AppColors.primary : AppColors.border)),
            child: Row(children: [
              Icon(current ? Icons.radio_button_checked : Icons.radio_button_off, size: 20, color: current ? AppColors.primary : AppColors.muted),
              const SizedBox(width: 10),
              Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(m.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: current ? AppColors.primary : AppColors.text)),
                Text('${m.subtitle.isEmpty ? '' : '${m.subtitle} · '}${m.students} طالب', style: TextStyle(color: AppColors.muted, fontSize: 11.5)),
              ])),
            ]),
          ),
        ),
      );
}

/// Drawer header block: the current module as a pill. Tapping it opens the
/// list of modules with an add button.
class ModulePill extends StatefulWidget {
  final String? email;
  final VoidCallback onClose; // closes the drawer
  const ModulePill({super.key, this.email, required this.onClose});
  @override
  State<ModulePill> createState() => _ModulePillState();
}

class _ModulePillState extends State<ModulePill> {
  bool open = false;
  Future<List<ModuleInfo>>? list;

  void _toggle() {
    setState(() {
      open = !open;
      if (open) list = context.read<AppState>().listModules();
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final name = app.course.name;
    final label = (name.isEmpty || name == 'اسم المقياس') ? 'مقياس بدون اسم' : name;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // The module line under his name: plain text, no filled pill, so the
      // drawer reads as one flat sheet. Tapping it still opens the list.
      InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: _toggle,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Flexible(
                child: Text(label,
                    softWrap: true,
                    style: TextStyle(
                        fontFamily: Ds.fontFamily,
                        color: AppColors.muted,
                        fontWeight: FontWeight.w600,
                        fontSize: 13.5))),
            const SizedBox(width: 6),
            Icon(open ? Icons.expand_less : Icons.unfold_more, color: AppColors.muted, size: 18),
          ]),
        ),
      ),
      if (open) ...[
        const SizedBox(height: 10),
        Padding(padding: EdgeInsets.only(bottom: 6), child: Text('اختر المقياس', style: TextStyle(color: AppColors.muted, fontSize: 11.5, fontWeight: FontWeight.w700))),
        FutureBuilder<List<ModuleInfo>>(
          future: list,
          builder: (c, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Padding(padding: EdgeInsets.all(12), child: Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4))));
            }
            if (snap.hasError) {
              return Padding(padding: EdgeInsets.all(8), child: Text('تعذّر تحميل المقاييس. تأكد من الاتصال.', style: TextStyle(color: AppColors.muted, fontSize: 12)));
            }
            return Column(children: [
              for (final m in snap.data!)
                ModuleRow(
                  m: m,
                  current: m.id == app.activeModule,
                  onTap: () {
                    widget.onClose();
                    app.switchModule(m.id);
                  },
                ),
            ]);
          },
        ),
        OutlinedButton.icon(
          onPressed: () {
            final nav = Navigator.of(context, rootNavigator: true);
            widget.onClose();
            showAddModuleSheetFor(nav.context, app);
          },
          icon: const Icon(Icons.add),
          label: const Text('إضافة مقياس'),
          style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 11), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
        ),
      ],
    ]);
  }
}

/// Bottom sheet to create a module. Creating it also opens it.
Future<void> showAddModuleSheet(BuildContext context) => showAddModuleSheetFor(context, context.read<AppState>());

Future<void> showAddModuleSheetFor(BuildContext context, AppState app) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (_) => ChangeNotifierProvider<AppState>.value(value: app, child: const AddModuleSheet()),
  );
}

class AddModuleSheet extends StatefulWidget {
  const AddModuleSheet({super.key});
  @override
  State<AddModuleSheet> createState() => _AddModuleSheetState();
}

class _AddModuleSheetState extends State<AddModuleSheet> {
  final name = TextEditingController();
  final specialty = TextEditingController();
  final level = TextEditingController();
  bool busy = false;
  CatalogLists lists = const CatalogLists();
  /// The module names the platform already carries, so he picks one instead of
  /// retyping it. Empty means the list could not be read and he types instead.
  List<ModuleName> names = const [];

  @override
  void initState() {
    super.initState();
    loadPlatformLists().then((v) {
      if (mounted) setState(() => lists = v);
    }).catchError((_) {});
    _loadNames();
  }

  Future<void> _loadNames() async {
    final app = context.read<AppState>();
    try {
      final v = await app.moduleNames();
      if (mounted) setState(() => names = v);
    } catch (_) {}
  }

  @override
  void dispose() {
    name.dispose();
    specialty.dispose();
    level.dispose();
    super.dispose();
  }

  /// Says, in words, that this module belongs to another teacher. Never a
  /// silent duplicate row and never a bare database error.
  Future<void> _refuse(String moduleName) => showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('هذا المقياس مسجّل عند أستاذ آخر'),
          content: Text(
              'مقياس «$moduleName» مسجّل عند أستاذ آخر في نفس التخصص والمستوى، فلا يمكن تسجيله مرتين. '
              'اختر مقياساً آخر من القائمة، أو غيّر التخصص أو المستوى إذا كان مقياسك مختلفاً عنه.'),
          actions: [
            TextButton(onPressed: () => Navigator.of(c).pop(), child: const Text('حسناً')),
          ],
        ),
      );

  Future<void> _save() async {
    final n = name.text.trim();
    if (n.isEmpty) {
      toast(context, 'اكتب اسم المقياس');
      return;
    }
    final app = context.read<AppState>();
    final nav = Navigator.of(context);
    setState(() => busy = true);
    final spec = specialty.text.trim();
    final lvl = level.text.trim();
    // Checked before the write, so he hears the refusal instead of watching a
    // row appear twice. The database enforces the same rule behind it.
    try {
      final fresh = await app.moduleNames(specialty: spec, level: lvl);
      final key = Student.matchKey(n);
      final held = fresh.any((x) => x.taken && Student.matchKey(x.name) == key);
      if (held) {
        if (mounted) setState(() => busy = false);
        if (mounted) await _refuse(n);
        return;
      }
    } catch (_) {
      // The list could not be read: the write still goes, and the database
      // still refuses a duplicate. Nothing is decided here on a failed read.
    }
    try {
      await app.addModule(name: n, specialty: spec, level: lvl);
      if (nav.canPop()) nav.pop();
    } catch (e) {
      if (mounted) setState(() => busy = false);
      if (!mounted) return;
      if (e.toString().contains('module-taken')) {
        await _refuse(n);
        return;
      }
      toast(context, 'تعذّرت الإضافة. تأكد من الاتصال وحاول مجدداً.');
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(18, 18, 18, 18 + MediaQuery.of(context).viewInsets.bottom),
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('إضافة مقياس جديد', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            PickOrType(
              controller: name,
              label: 'اسم المقياس',
              hint: 'اختر من مقاييس القسم أو اكتب اسماً جديداً',
              options: [for (final m in names) m.name],
            ),
            // The specialty comes from the same list the student registration
            // uses; the faculty name is not a specialty and must not be typed
            // here, which is how a catalog entry ended up published for
            // «علوم انسانية واجتماعية» instead of the specialty itself.
            PickOrType(controller: specialty, label: 'التخصص', hint: 'اختر التخصص', options: lists.specialties, strict: lists.specialties.isNotEmpty),
            PickOrType(controller: level, label: 'المستوى / السنة', hint: 'مثال: ليسانس 1', options: lists.years),
            FilledButton(
              onPressed: busy ? null : _save,
              style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
              child: Text(busy ? 'جارٍ الإضافة...' : 'إضافة وفتحه'),
            ),
            const SizedBox(height: 6),
            Text('بعدها تضيف طلبته وتنشره بنفس طريقة المقياس الأول.', textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted, fontSize: 12)),
          ]),
        ),
      );
}

/// "مقاييسي": a card per module with the current one marked.
class ModulesScreen extends StatefulWidget {
  const ModulesScreen({super.key});
  @override
  State<ModulesScreen> createState() => _ModulesScreenState();
}

class _ModulesScreenState extends State<ModulesScreen> {
  late Future<List<ModuleInfo>> list = context.read<AppState>().listModules();

  void _reload() => setState(() => list = context.read<AppState>().listModules());

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Scaffold(
      appBar: AppBar(title: const Text('مقاييسي')),
      body: FutureBuilder<List<ModuleInfo>>(
        future: list,
        builder: (c, snap) {
          if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          if (snap.hasError) return const Center(child: Text('تعذّر تحميل المقاييس. تأكد من الاتصال.'));
          return ListView(padding: const EdgeInsets.all(14), children: [
            for (final m in snap.data!) _card(context, app, m),
            FilledButton.icon(
              onPressed: () async {
                await showAddModuleSheet(context);
                if (mounted) _reload();
              },
              icon: const Icon(Icons.add),
              label: const Text('إضافة مقياس جديد'),
              style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
            ),
            // With no module yet the screen is the add button and nothing
            // else: the note explains switching between modules, which is not
            // what a new account is doing.
            if (snap.data!.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text('لكل مقياس طلبته وحضوره ونقاطه وبحوثه ورمز بوابته. التبديل لا يحذف شيئاً.', textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted, fontSize: 12)),
            ],
          ]);
        },
      ),
    );
  }

  /// Deletes a module. A module that still has students is refused with a
  /// plain message: his attendance, grades and research live under it.
  Future<void> _delete(BuildContext context, AppState app, ModuleInfo m) async {
    final messenger = ScaffoldMessenger.of(context);
    if (m.students > 0) {
      await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('لا يمكن حذف المقياس'),
          content: Text('المقياس «${m.title}» فيه ${m.students} طالب. انقل الطلبة إلى مقياس آخر أو امسحهم من القائمة أولاً، ثم أعد المحاولة.'),
          actions: [
            TextButton(onPressed: () => Navigator.of(c).pop(), child: const Text('حسناً')),
          ],
        ),
      );
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('حذف المقياس'),
        content: Text('سيُحذف المقياس «${m.title}» مع سجلّه في الكتالوج وبوابته وما نُشر تحتها. لا يمكن التراجع.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(false), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () => Navigator.of(c).pop(true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.bad),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await app.deleteModule(m.id);
    } catch (_) {
      messenger.showSnackBar(const SnackBar(content: Text('تعذّر حذف المقياس. تحقق من الاتصال وحاول مرة أخرى.')));
    }
    if (mounted) _reload();
  }

  Widget _card(BuildContext context, AppState app, ModuleInfo m) {
    final cur = m.id == app.activeModule;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: softCard().copyWith(border: Border.all(color: cur ? AppColors.primary : AppColors.border, width: cur ? 1.6 : 1)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(m.title, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800))),
          IconButton(
            tooltip: 'حذف المقياس',
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.delete_outline, size: 20),
            color: AppColors.muted,
            onPressed: () => _delete(context, app, m),
          ),
          if (cur)
            Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(20)),
                child: const Text('المقياس الحالي', style: TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w700))),
        ]),
        if (m.subtitle.isNotEmpty) ...[const SizedBox(height: 4), Text(m.subtitle, style: TextStyle(color: AppColors.muted, fontSize: 12.5))],
        const SizedBox(height: 10),
        Row(children: [
          Icon(Icons.groups_outlined, size: 18, color: AppColors.muted),
          const SizedBox(width: 4),
          Text('${m.students} طالب', style: const TextStyle(fontSize: 12.5)),
          if (m.code.isNotEmpty) ...[
            const SizedBox(width: 16),
            Icon(Icons.vpn_key_outlined, size: 18, color: AppColors.muted),
            const SizedBox(width: 4),
            Text(m.code, textDirection: TextDirection.ltr, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
          ],
          const Spacer(),
          if (!cur)
            FilledButton(
              onPressed: () async {
                final nav = Navigator.of(context);
                await app.switchModule(m.id);
                if (nav.canPop()) nav.pop();
              },
              style: FilledButton.styleFrom(minimumSize: const Size(0, 36), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
              child: const Text('التبديل إليه'),
            ),
        ]),
      ]),
    );
  }
}
