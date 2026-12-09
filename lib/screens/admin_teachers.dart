import 'package:material_ui/material_ui.dart';

import '../admin_store.dart';
import '../widgets.dart';
import 'admin_ui.dart';

/// The teachers screen: every account, searchable, with the decision buttons.
class AdminTeachers extends StatefulWidget {
  final AdminStore store;
  const AdminTeachers({super.key, required this.store});

  @override
  State<AdminTeachers> createState() => _AdminTeachersState();
}

class _AdminTeachersState extends State<AdminTeachers> {
  final _search = TextEditingController();
  List<AccountRow> accounts = const [];
  List<ModuleRow> modules = const [];
  int tab = 0;
  bool busy = false;

  @override
  void initState() {
    super.initState();
    _search.addListener(() => setState(() {}));
    _load();
  }

  Future<void> _load() async {
    try {
      final a = await widget.store.accounts();
      final m = await widget.store.modules();
      if (!mounted) return;
      setState(() {
        accounts = a;
        modules = m;
      });
    } catch (_) {
      if (mounted) toast(context, 'تعذر تحميل الحسابات.');
    }
  }

  Future<void> _act(Future<void> Function() f, String ok) async {
    setState(() => busy = true);
    try {
      await f();
      await _load();
      if (mounted) toast(context, ok);
    } catch (_) {
      if (mounted) toast(context, 'تعذر التنفيذ. تحقق من الاتصال ثم أعد المحاولة.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  // The screen is about teachers: admins are promoted teachers and stay here.
  bool _staff(AccountRow r) => r.isTeacher || r.role == 'admin';
  bool _isPending(AccountRow r) => r.isTeacher && !r.approved && !r.suspended;
  bool _isActive(AccountRow r) => _staff(r) && !r.suspended && (r.role == 'admin' || r.approved);

  int _modulesOf(String uid) => modules.where((m) => m.ownerUid == uid).length;

  List<AccountRow> get _shown {
    final q = _search.text.trim().toLowerCase();
    return [
      for (final r in accounts)
        if (_staff(r)
            && (tab == 0 || (tab == 1 && _isPending(r)) || (tab == 2 && _isActive(r)))
            && (q.isEmpty || r.name.toLowerCase().contains(q) || r.email.toLowerCase().contains(q)))
          r
    ];
  }

  @override
  Widget build(BuildContext context) {
    final teachers = accounts.where(_staff).length;
    final pending = accounts.where(_isPending).length;
    final active = accounts.where(_isActive).length;
    final shown = _shown;
    return RefreshIndicator(
      onRefresh: _load,
      child: Stack(children: [
        AdminHeader(
          title: 'الأساتذة',
          subtitle: '$teachers حسابات · $pending بانتظار الموافقة',
          initial: 'أ',
        ),
        ListView(
          padding: EdgeInsets.zero,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 132, 16, 0),
              child: Container(
                height: 50,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: const [BoxShadow(color: AdminColors.shadow, blurRadius: 18, offset: Offset(0, 6))],
                ),
                child: Row(children: [
                  const Icon(Icons.search, color: Color(0xFF94A3B8), size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _search,
                      style: const TextStyle(fontSize: 13.5, color: AdminColors.text),
                      decoration: const InputDecoration(
                        hintText: 'بحث بالاسم أو البريد...',
                        hintStyle: TextStyle(color: Color(0xFF94A3B8), fontSize: 13.5),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        isDense: true,
                        filled: false,
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                  ),
                ]),
              ),
            ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: AdminTabs(
                labels: ['الكل $teachers', 'بانتظار $pending', 'نشط $active'],
                index: tab,
                onTap: (i) => setState(() => tab = i),
              ),
            ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: shown.isEmpty
                  ? const AdminCard(
                      child: Row(children: [
                        Icon(Icons.person_off_outlined, color: AdminColors.muted, size: 20),
                        SizedBox(width: 8),
                        Expanded(child: Text('لا يوجد حساب في هذا القسم.', style: TextStyle(fontSize: 13, color: AdminColors.muted))),
                      ]),
                    )
                  : Column(
                      children: [
                        for (final r in shown)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: _AccountCard(
                              row: r,
                              modules: _modulesOf(r.uid),
                              busy: busy,
                              onApprove: () => _act(() => widget.store.approveTeacher(r.uid), 'تمت الموافقة'),
                              onReject: () async {
                                if (!await confirmDialog(context, 'رفض حساب ${r.name}؟ يبقى الحساب موقوفا ولا يستطيع الدخول.', ok: 'رفض', danger: true)) return;
                                await _act(() => widget.store.rejectTeacher(r.uid), 'تم الرفض');
                              },
                              onSuspend: () async {
                                if (!await confirmDialog(context, 'إيقاف حساب ${r.name}؟ يحتفظ ببياناته ولا يستطيع الدخول.', ok: 'إيقاف', danger: true)) return;
                                await _act(() => widget.store.setSuspended(r.uid, suspended: true), 'تم الإيقاف');
                              },
                              onRestore: () => _act(() => widget.store.setSuspended(r.uid, suspended: false), 'تم إرجاع الحساب'),
                              onProfile: () => showAccountSheet(context, widget.store, r, modules: _modulesOf(r.uid), onChanged: _load),
                            ),
                          ),
                      ],
                    ),
            ),
            const SizedBox(height: 26),
          ],
        ),
      ]),
    );
  }
}

class _AccountCard extends StatelessWidget {
  final AccountRow row;
  final int modules;
  final bool busy;
  final VoidCallback onApprove, onReject, onSuspend, onRestore, onProfile;
  const _AccountCard({
    required this.row,
    required this.modules,
    required this.busy,
    required this.onApprove,
    required this.onReject,
    required this.onSuspend,
    required this.onRestore,
    required this.onProfile,
  });

  @override
  Widget build(BuildContext context) {
    final pending = row.isTeacher && !row.approved && !row.suspended;
    final sub = row.email.isNotEmpty
        ? row.email
        : (row.isTeacher ? '$modules مقاييس' : 'حساب طالب');
    return AdminCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          AdminAvatar(initial: row.name, fg: row.suspended ? AdminColors.red : null, bg: row.suspended ? AdminColors.redBg : null),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(row.name.isEmpty ? row.uid : row.name,
                  style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: AdminColors.text)),
              const SizedBox(height: 3),
              Text(sub,
                  textDirection: row.email.isEmpty ? null : TextDirection.ltr,
                  textAlign: row.email.isEmpty ? TextAlign.start : TextAlign.right,
                  style: const TextStyle(fontSize: 12.5, color: AdminColors.muted)),
              if (row.email.isNotEmpty && row.isTeacher)
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text('$modules مقاييس', style: const TextStyle(fontSize: 12, color: AdminColors.muted)),
                ),
            ]),
          ),
          if (row.suspended)
            AdminChip.stopped()
          else if (pending)
            AdminChip.pending()
          else
            AdminChip.active(row.role == 'admin' ? 'مدير' : 'نشط'),
        ]),
        const SizedBox(height: 12),
        if (pending)
          Row(children: [
            Expanded(child: AdminPrimaryButton(label: 'قبول', icon: Icons.check, onPressed: busy ? null : onApprove)),
            const SizedBox(width: 10),
            Expanded(child: AdminQuietButton(label: 'رفض', icon: Icons.close, onPressed: busy ? null : onReject)),
          ])
        else if (row.suspended)
          SizedBox(
            width: double.infinity,
            child: AdminOutlineButton(label: 'إرجاع الحساب', onPressed: busy ? null : onRestore),
          )
        else
          Row(children: [
            Expanded(child: AdminOutlineButton(label: 'عرض الملف', onPressed: onProfile)),
            const SizedBox(width: 10),
            Expanded(child: AdminQuietButton(label: 'إيقاف', onPressed: busy ? null : onSuspend)),
          ]),
      ]),
    );
  }
}

/// What the admin may see about one account, and the one action left on it.
Future<void> showAccountSheet(
  BuildContext context,
  AdminStore store,
  AccountRow row, {
  int modules = 0,
  VoidCallback? onChanged,
}) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (c) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            AdminAvatar(initial: row.name, size: 48),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(row.name.isEmpty ? row.uid : row.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                if (row.email.isNotEmpty)
                  Text(row.email, textDirection: TextDirection.ltr, style: const TextStyle(fontSize: 12.5, color: AdminColors.muted)),
              ]),
            ),
          ]),
          const SizedBox(height: 16),
          _kv('الدور', row.role == 'admin' ? 'مدير المنصة' : (row.isTeacher ? 'أستاذ' : 'طالب')),
          if (row.isTeacher) _kv('الموافقة', row.approved ? 'مقبول' : 'بانتظار الموافقة'),
          _kv('الحالة', row.suspended ? 'موقوف' : 'نشط'),
          if (row.isTeacher) _kv('المقاييس المنشورة', '$modules'),
          const SizedBox(height: 8),
          const Text(
            'لا يطّلع المدير على نقاط الطلبة ولا على حضورهم ولا على قوائمهم.',
            style: TextStyle(fontSize: 12.5, color: AdminColors.muted, height: 1.5),
          ),
          if (row.isTeacher && row.approved && !row.suspended && row.role == 'teacher') ...[
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: AdminOutlineButton(
                label: 'ترقية إلى مدير',
                onPressed: () async {
                  if (!await confirmDialog(c, 'ترقية ${row.name} إلى مدير؟ يصبح قادرا على قبول الأساتذة وإيقاف الحسابات. لا رجوع عن هذا من التطبيق.', ok: 'ترقية', danger: true)) return;
                  try {
                    await store.promoteAdmin(row.uid);
                    if (c.mounted) Navigator.of(c).pop();
                    onChanged?.call();
                  } catch (_) {
                    if (c.mounted) toast(c, 'تعذرت الترقية. تحقق من الاتصال.');
                  }
                },
              ),
            ),
          ],
        ]),
      ),
    ),
  );
}

Widget _kv(String k, String v) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(children: [
        Text(k, style: const TextStyle(fontSize: 13, color: AdminColors.muted)),
        const Spacer(),
        Text(v, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AdminColors.text)),
      ]),
    );
