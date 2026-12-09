import 'package:material_ui/material_ui.dart';

import '../admin_store.dart';
import '../widgets.dart';
import 'admin_ui.dart';

/// Every student account: search by name or registration number, see what he
/// signed up with, and block him or give him back his access.
class AdminStudents extends StatefulWidget {
  final AdminStore store;
  const AdminStudents({super.key, required this.store});

  @override
  State<AdminStudents> createState() => _AdminStudentsState();
}

class _AdminStudentsState extends State<AdminStudents> {
  final _search = TextEditingController();
  List<AccountRow> accounts = const [];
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
      if (!mounted) return;
      setState(() => accounts = a);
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

  List<AccountRow> get _students => [for (final r in accounts) if (r.isStudent) r];

  bool _verified(AccountRow r) => r.verified && !r.suspended;
  bool _waiting(AccountRow r) => !r.verified && !r.suspended;

  List<AccountRow> get _shown {
    final q = _search.text.trim().toLowerCase();
    return [
      for (final r in _students)
        if ((tab == 0 || (tab == 1 && _verified(r)) || (tab == 2 && _waiting(r)) || (tab == 3 && r.suspended))
            && (q.isEmpty ||
                r.name.toLowerCase().contains(q) ||
                r.regNo.toLowerCase().contains(q) ||
                r.email.toLowerCase().contains(q)))
          r
    ];
  }

  @override
  Widget build(BuildContext context) {
    final all = _students;
    final waiting = all.where(_waiting).length;
    final blocked = all.where((r) => r.suspended).length;
    final shown = _shown;
    return RefreshIndicator(
      onRefresh: _load,
      child: Stack(children: [
        AdminHeader(
          title: 'الطلبة',
          subtitle: '${all.length} حسابا · $waiting بانتظار التوثيق · $blocked محجوب',
          initial: 'ط',
        ),
        ListView(
          padding: EdgeInsets.zero,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 132, 16, 0),
              child: AdminSearchField(controller: _search, hint: 'بحث بالاسم أو رقم التسجيل...'),
            ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: AdminTabs(
                labels: ['الكل', 'موثّق', 'بانتظار', 'موقوف'],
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
                        Icon(Icons.school_outlined, color: AdminColors.muted, size: 20),
                        SizedBox(width: 8),
                        Expanded(child: Text('لا يوجد طالب في هذا القسم.', style: TextStyle(fontSize: 13, color: AdminColors.muted))),
                      ]),
                    )
                  : Column(
                      children: [
                        for (final r in shown)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: _StudentCard(
                              row: r,
                              busy: busy,
                              onOpen: () => showStudentSheet(context, widget.store, r, onChanged: _load),
                              onBlock: () async {
                                if (!await confirmDialog(context, 'حجب حساب ${r.name}؟ يدخل الطالب بحسابه لكن لا يستطيع التسجيل ولا إرسال أي شيء.', ok: 'حجب', danger: true)) return;
                                await _act(() => widget.store.setSuspended(r.uid, suspended: true), 'تم الحجب');
                              },
                              onRestore: () => _act(() => widget.store.setSuspended(r.uid, suspended: false), 'تم إرجاع الحساب'),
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

class _StudentCard extends StatelessWidget {
  final AccountRow row;
  final bool busy;
  final VoidCallback onOpen, onBlock, onRestore;
  const _StudentCard({required this.row, required this.busy, required this.onOpen, required this.onBlock, required this.onRestore});

  @override
  Widget build(BuildContext context) {
    final where = [row.specialty, row.year, row.group].where((e) => e.isNotEmpty).join(' · ');
    return AdminCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          AdminAvatar(initial: row.name, fg: row.suspended ? AdminColors.red : null, bg: row.suspended ? AdminColors.redBg : null),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(row.name.isEmpty ? row.uid : row.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: AdminColors.text)),
              if (row.regNo.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text(row.regNo,
                      textDirection: TextDirection.ltr,
                      textAlign: TextAlign.right,
                      style: const TextStyle(fontSize: 12.5, color: AdminColors.muted)),
                ),
              if (where.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text(where,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, color: AdminColors.muted)),
                ),
            ]),
          ),
          if (row.suspended)
            AdminChip.stopped()
          else if (row.verified)
            AdminChip.active('موثّق')
          else
            AdminChip.pending('بانتظار'),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: AdminOutlineButton(label: 'عرض الملف', onPressed: onOpen)),
          const SizedBox(width: 10),
          Expanded(
            child: row.suspended
                ? AdminQuietButton(label: 'إرجاع', icon: Icons.undo, onPressed: busy ? null : onRestore)
                : AdminQuietButton(label: 'حجب', icon: Icons.block, onPressed: busy ? null : onBlock),
          ),
        ]),
      ]),
    );
  }
}

/// What the admin may see about one student, and the block switch.
Future<void> showStudentSheet(
  BuildContext context,
  AdminStore store,
  AccountRow row, {
  VoidCallback? onChanged,
}) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (c) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(c).height * 0.82),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            AdminAvatar(initial: row.name, size: 48),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(row.name.isEmpty ? row.uid : row.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                if (row.regNo.isNotEmpty)
                  Text(row.regNo, textDirection: TextDirection.ltr, style: const TextStyle(fontSize: 12.5, color: AdminColors.muted)),
              ]),
            ),
            row.suspended ? AdminChip.stopped() : AdminChip.active(),
          ]),
          const SizedBox(height: 16),
          _kv('رقم التسجيل', row.regNo.isEmpty ? '—' : row.regNo),
          _kv('التخصص', row.specialty.isEmpty ? '—' : row.specialty),
          _kv('السنة', row.year.isEmpty ? '—' : row.year),
          _kv('الفوج', row.group.isEmpty ? '—' : row.group),
          _kv('بطاقة الطالب', row.verified ? 'موثّقة' : 'بانتظار التوثيق'),
          _kv('الحالة', row.suspended ? 'محجوب' : 'نشط'),
          if (row.email.isNotEmpty) _kv('البريد', row.email),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: row.suspended
                ? AdminPrimaryButton(
                    label: 'إرجاع الحساب',
                    icon: Icons.undo,
                    onPressed: () async {
                      try {
                        await store.setSuspended(row.uid, suspended: false);
                        if (c.mounted) Navigator.of(c).pop();
                        onChanged?.call();
                      } catch (_) {
                        if (c.mounted) toast(c, 'تعذر التنفيذ. تحقق من الاتصال.');
                      }
                    },
                  )
                : AdminQuietButton(
                    label: 'حجب الحساب',
                    icon: Icons.block,
                    onPressed: () async {
                      if (!await confirmDialog(c, 'حجب حساب ${row.name}؟ يحتفظ ببياناته ولا يستطيع الدخول.', ok: 'حجب', danger: true)) return;
                      try {
                        await store.setSuspended(row.uid, suspended: true);
                        if (c.mounted) Navigator.of(c).pop();
                        onChanged?.call();
                      } catch (_) {
                        if (c.mounted) toast(c, 'تعذر التنفيذ. تحقق من الاتصال.');
                      }
                    },
                  ),
          ),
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
        Flexible(
          child: Text(v,
              textAlign: TextAlign.left,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AdminColors.text)),
        ),
      ]),
    );
