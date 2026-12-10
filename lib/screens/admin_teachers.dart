import 'package:material_ui/material_ui.dart';

import '../admin_store.dart';
import '../auth_service.dart';
import '../widgets.dart';
import 'admin_ui.dart';

/// The teachers screen: every account, searchable, with the decision buttons.
class AdminTeachers extends StatefulWidget {
  final AdminStore store;

  /// Used only to send a teacher a password-reset mail.
  final AuthService? service;
  const AdminTeachers({super.key, required this.store, this.service});

  @override
  State<AdminTeachers> createState() => _AdminTeachersState();
}

class _AdminTeachersState extends State<AdminTeachers> {
  final _search = TextEditingController();
  List<AccountRow> accounts = const [];
  List<ModuleRow> modules = const [];
  Map<String, int> studentsOf = const {};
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
      Map<String, int> s = const {};
      try {
        s = await widget.store.studentsPerTeacher();
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        accounts = a;
        modules = m;
        studentsOf = s;
      });
    } catch (_) {
      if (mounted) toast(context, 'تعذر تحميل الحسابات.');
    }
  }

  /// Writes one line in the managers' log; a failed line never blocks the act.
  Future<void> _log(String action, String target, [String detail = '']) =>
      widget.store.logAction(action: action, target: target, detail: detail);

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

  List<ModuleRow> _ownedBy(String uid) => [for (final m in modules) if (m.ownerUid == uid) m];

  List<AccountRow> get _shown {
    final q = _search.text.trim().toLowerCase();
    return [
      for (final r in accounts)
        if (_staff(r)
            && (tab == 0 || (tab == 1 && _isPending(r)) || (tab == 2 && _isActive(r)) || (tab == 3 && r.suspended))
            && (q.isEmpty || r.name.toLowerCase().contains(q) || r.email.toLowerCase().contains(q)))
          r
    ];
  }

  @override
  Widget build(BuildContext context) {
    final teachers = accounts.where(_staff).length;
    final pending = accounts.where(_isPending).length;
    final active = accounts.where(_isActive).length;
    final stopped = accounts.where((r) => _staff(r) && r.suspended).length;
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
              child: AdminSearchField(controller: _search, hint: 'بحث بالاسم أو البريد...'),
            ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: AdminTabs(
                labels: ['الكل', 'بانتظار $pending', 'نشط $active', 'موقوف $stopped'],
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
                                students: studentsOf[r.uid] ?? 0,
                              busy: busy,
                              onApprove: () => _act(() async {
                                await widget.store.approveTeacher(r.uid);
                                await _log('approve', r.name);
                              }, 'تمت الموافقة'),
                              onReject: () async {
                                if (!await confirmDialog(context, 'رفض حساب ${r.name}؟ يبقى الحساب موقوفا ولا يستطيع الدخول.', ok: 'رفض', danger: true)) return;
                                await _act(() async {
                                  await widget.store.rejectTeacher(r.uid);
                                  await _log('reject', r.name);
                                }, 'تم الرفض');
                              },
                              onSuspend: () async {
                                if (!await confirmDialog(context, 'إيقاف حساب ${r.name}؟ يحتفظ ببياناته ولا يستطيع الدخول.', ok: 'إيقاف', danger: true)) return;
                                await _act(() async {
                                  await widget.store.setSuspended(r.uid, suspended: true);
                                  await _log('suspend', r.name);
                                }, 'تم الإيقاف');
                              },
                              onRestore: () => _act(() async {
                                await widget.store.setSuspended(r.uid, suspended: false);
                                await _log('restore', r.name);
                              }, 'تم إرجاع الحساب'),
                              onProfile: () => showAccountSheet(
                                context,
                                widget.store,
                                r,
                                modules: _modulesOf(r.uid),
                                students: studentsOf[r.uid] ?? 0,
                                owned: _ownedBy(r.uid),
                                service: widget.service,
                                onChanged: _load,
                              ),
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
  final int modules, students;
  final bool busy;
  final VoidCallback onApprove, onReject, onSuspend, onRestore, onProfile;
  const _AccountCard({
    required this.row,
    required this.modules,
    this.students = 0,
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
        : (row.isTeacher ? '$modules مقاييس · $students طالب' : 'حساب طالب');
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
                  child: Text('$modules مقاييس · $students طالب',
                      style: const TextStyle(fontSize: 12, color: AdminColors.muted)),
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
        else if (row.role == 'admin')
          // The rules never suspend an admin: the button would only fail.
          SizedBox(
            width: double.infinity,
            child: AdminOutlineButton(label: 'عرض الملف', onPressed: onProfile),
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
  int students = 0,
  List<ModuleRow> owned = const [],
  AuthService? service,
  VoidCallback? onChanged,
}) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.white,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (c) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(c).height * 0.82),
        child: SingleChildScrollView(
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
          if (row.isTeacher) _kv('الطلبة', '$students'),
          if (row.isTeacher && owned.isNotEmpty) ...[
            const SizedBox(height: 4),
            const Text('مقاييسه:', style: TextStyle(fontSize: 12.5, color: AdminColors.muted)),
            const SizedBox(height: 6),
            for (final m in owned.take(6))
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(children: [
                  const Icon(Icons.menu_book_outlined, size: 14, color: AdminColors.muted),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      [m.module, m.specialty, m.year].where((e) => e.isNotEmpty).join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12.5, color: AdminColors.text),
                    ),
                  ),
                ]),
              ),
            if (owned.length > 6)
              Text('و${owned.length - 6} أخرى', style: const TextStyle(fontSize: 12, color: AdminColors.muted)),
          ],
          if (row.isStudent) ...[
            _kv('رقم التسجيل', row.regNo.isEmpty ? '—' : row.regNo),
            _kv('التخصص', row.specialty.isEmpty ? '—' : row.specialty),
            _kv('السنة', row.year.isEmpty ? '—' : row.year),
            _kv('الفوج', row.group.isEmpty ? '—' : row.group),
            _kv('بطاقة الطالب', row.verified ? 'موثّقة' : 'بانتظار التوثيق'),
          ],
          if (row.isTeacher && row.email.isNotEmpty && service != null) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: AdminOutlineButton(
                label: 'إرسال رابط إعادة تعيين كلمة السر',
                icon: Icons.mail_outline,
                onPressed: () async {
                  try {
                    await service.resetPassword(row.email);
                    if (c.mounted) toast(c, 'أرسلنا رابط إعادة التعيين إلى بريده.');
                  } catch (_) {
                    if (c.mounted) toast(c, 'تعذر الإرسال. تحقق من الاتصال.');
                  }
                },
              ),
            ),
          ],
          if (row.isTeacher && row.role == 'teacher') ...[
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: AdminQuietButton(
                label: 'حذف الأستاذ',
                icon: Icons.delete_outline,
                onPressed: () async {
                  final first = await confirmDialog(c, 'حذف حساب ${row.name}؟ يُمحى ملفه ومقاييسه وبيانات طلبته من المنصة.', ok: 'حذف', danger: true);
                  if (!first || !c.mounted) return;
                  final second = await confirmDialog(c, 'هذا لا رجعة فيه. تأكيد الحذف النهائي؟', ok: 'حذف نهائي', danger: true);
                  if (!second || !c.mounted) return;
                  try {
                    await store.deleteTeacher(row.uid);
                    await store.logAction(action: 'delete_teacher', target: row.name);
                    if (c.mounted) Navigator.of(c).pop();
                    onChanged?.call();
                  } catch (_) {
                    if (c.mounted) toast(c, 'تعذر الحذف. تحقق من الاتصال.');
                  }
                },
              ),
            ),
          ],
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
