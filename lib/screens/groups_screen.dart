import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../assignments.dart';
import '../auth_service.dart' show loadPlatformLists;
import '../design_system.dart';
import '../widgets.dart';
import 'group_picker.dart';

/// The teacher's groups for the module he has open, as a destination of its own.
///
/// It is the same card that sits under الإعدادات -> نشر المقياس: [GroupPicker] is
/// used as it is, so the lock on a group another teacher took, the refusal and
/// the save keep living in one place. Nothing here is a copy of that card.
class GroupsScreen extends StatefulWidget {
  /// Test seams. When [loadTaken] and [save] are given the screen never talks
  /// to Firestore, which is how the preview test renders it with real data.
  final List<String>? options;
  final List<String>? initial;
  final Future<List<TakenGroup>> Function()? loadTaken;
  final Future<GroupClaim> Function(List<String> groups)? save;
  final String? moduleName;

  const GroupsScreen({
    super.key,
    this.options,
    this.initial,
    this.loadTaken,
    this.save,
    this.moduleName,
  });

  @override
  State<GroupsScreen> createState() => _GroupsScreenState();
}

class _GroupsScreenState extends State<GroupsScreen> {
  AssignmentService? _svc;
  List<String> _mine = const [];
  List<String> _options = const [];
  String _moduleName = '';
  bool _loading = true;
  bool _failed = false;
  bool _noModule = false;
  bool _started = false;

  bool get _injected => widget.loadTaken != null && widget.save != null;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (_injected) {
      _mine = widget.initial ?? const [];
      _options = widget.options ?? const [];
      _moduleName = widget.moduleName ?? '';
      _loading = false;
      return;
    }
    _load();
  }

  Future<void> _load() async {
    final app = context.read<AppState>();
    final code = app.course.portalCode;
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    if (code.isEmpty) {
      // Nothing is broken here: he has no module yet, so there is nothing to
      // read. Saying "check your connection" would send him looking for a
      // problem that does not exist.
      if (mounted) setState(() { _loading = false; _noModule = true; });
      return;
    }
    if (uid.isEmpty) {
      if (mounted) setState(() { _loading = false; _failed = true; });
      return;
    }
    try {
      final svc = AssignmentService();
      final mine = await svc.myGroups(code, yearKeyOf(app.course.level), uid);
      List<String> opts = const [];
      try {
        opts = (await loadPlatformLists()).groups;
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _svc = svc;
        _mine = mine;
        _options = opts;
        _moduleName = app.course.name;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() { _loading = false; _failed = true; });
    }
  }

  Future<List<TakenGroup>> _loadTaken() {
    if (_injected) return widget.loadTaken!();
    final app = context.read<AppState>();
    return _svc!.takenGroups(app.course.portalCode, yearKeyOf(app.course.level));
  }

  Future<GroupClaim> _save(List<String> groups) async {
    if (_injected) return widget.save!(groups);
    final app = context.read<AppState>();
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    final code = app.course.portalCode;
    final r = await _svc!.claimGroups(
      moduleId: code,
      moduleName: app.course.name,
      specialty: app.course.specialty,
      year: app.course.level,
      portalCode: code,
      teacherUid: uid,
      groups: groups,
    );
    if (mounted) setState(() => _mine = r.mine);
    return r;
  }

  @override
  Widget build(BuildContext context) {
    return DsPage(
      title: 'أفواج',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (_moduleName.trim().isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 12, right: 6),
            child: Text(_moduleName, style: Ds.sub.copyWith(fontWeight: FontWeight.w600)),
          ),
        if (_loading)
          DsCard(child: DsLoading(lines: 3))
        else if (_noModule)
          DsEmpty(
            icon: Icons.groups_2_outlined,
            title: 'لم تحدّد مقياسك بعد',
            body: 'اكتب اسم المقياس والتخصص والسنة في «الإعدادات»، ثم انشر المقياس مرة واحدة. بعدها تظهر أفواجك هنا وتختارها.',
          )
        else if (_failed)
          DsError(
            title: 'تعذّر قراءة أفواجك',
            body: 'تأكد من الاتصال، وأنك داخل بحساب الأستاذ، ثم أعد المحاولة.',
            onRetry: () {
              setState(() { _loading = true; _failed = false; });
              _load();
            },
          )
        else
          DsCard(
            child: GroupPicker(
              options: _options,
              initial: _mine,
              loadTaken: _loadTaken,
              save: _save,
              onSaved: (g) => setState(() => _mine = g),
            ),
          ),
      ]),
    );
  }
}
