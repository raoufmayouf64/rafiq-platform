import 'package:material_ui/material_ui.dart';

import '../admin_store.dart';
import '../widgets.dart';
import '../auth_service.dart';
import 'admin_more.dart';
import 'admin_requests.dart';
import 'admin_ui.dart';

/// The admin home: the platform numbers, the teachers waiting, the notices.
class AdminHome extends StatefulWidget {
  final AdminStore store;
  final Account account;
  final ValueChanged<int>? onGoTab;
  final VoidCallback? onAvatarTap;
  const AdminHome({super.key, required this.store, required this.account, this.onGoTab, this.onAvatarTap});

  @override
  State<AdminHome> createState() => _AdminHomeState();
}

class _AdminHomeState extends State<AdminHome> {
  AdminStats? stats;
  List<TeacherRequest> pending = const [];
  List<Notice> notices = const [];
  int requests = 0;
  bool busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final s = await widget.store.stats();
      final p = await widget.store.pendingTeachers();
      final n = await widget.store.notices();
      var req = 0;
      try {
        req = (await widget.store.pendingCards()).length + (await widget.store.pendingJoins()).length;
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        stats = s;
        pending = p;
        notices = n;
        requests = req;
      });
    } catch (_) {
      if (mounted) setState(() => stats ??= const AdminStats());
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

  @override
  Widget build(BuildContext context) {
    final s = stats ?? const AdminStats();
    return RefreshIndicator(
      onRefresh: _load,
      child: Stack(children: [
        AdminHeader(
          title: 'لوحة المدير',
          subtitle: 'منصة الرفيق · السنة الجامعية ${DateTime.now().year}',
          initial: widget.account.first,
          onAvatarTap: widget.onAvatarTap,
        ),
        ListView(
          padding: EdgeInsets.zero,
          children: [
            const SizedBox(height: 128),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: _Stat(value: '${s.teachers}', label: 'أساتذة', icon: Icons.groups_outlined, bg: AdminColors.tealBg, fg: AdminColors.primary)),
                  const SizedBox(width: 12),
                  Expanded(child: _Stat(value: '${s.students}', label: 'طالب', icon: Icons.school_outlined, bg: AdminColors.blueBg, fg: AdminColors.blue)),
                ]),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(child: _Stat(value: '${s.modules}', label: 'مقياس', icon: Icons.menu_book_outlined, bg: AdminColors.greenBg, fg: AdminColors.green)),
                  const SizedBox(width: 12),
                  Expanded(child: _Stat(value: '${s.pending}', label: 'طلب معلق', icon: Icons.schedule_outlined, bg: AdminColors.orangeBg, fg: AdminColors.orange)),
                ]),
                const SizedBox(height: 20),
                const AdminSection(title: 'إجراءات سريعة'),
                AdminCard(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
                  child: Row(children: [
                    Expanded(child: _Quick(icon: Icons.groups_outlined, label: 'الأساتذة', onTap: () => widget.onGoTab?.call(1))),
                    Expanded(child: _Quick(icon: Icons.school_outlined, label: 'الطلبة', onTap: () => widget.onGoTab?.call(2))),
                    Expanded(child: _Quick(icon: Icons.menu_book_outlined, label: 'الكتالوج', onTap: () => widget.onGoTab?.call(3))),
                  ]),
                ),
                const SizedBox(height: 20),
                AdminCard(
                  margin: EdgeInsets.zero,
                  padding: const EdgeInsets.all(12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () async {
                      await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => AdminRequests(store: widget.store)));
                      _load();
                    },
                    child: Row(children: [
                      AdminIconTile(icon: Icons.inbox_outlined, bg: AdminColors.orangeBg, fg: AdminColors.orange),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          const Text('الطلبات', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800)),
                          const SizedBox(height: 2),
                          Text(
                            requests == 0 ? 'بطاقات الطلبة وطلبات الانضمام' : '$requests بانتظار قرارك',
                            style: TextStyle(fontSize: 12.5, color: requests == 0 ? AdminColors.muted : AdminColors.orange, fontWeight: requests == 0 ? FontWeight.w400 : FontWeight.w700),
                          ),
                        ]),
                      ),
                      const Icon(Icons.chevron_left, color: AdminColors.muted),
                    ]),
                  ),
                ),
                const SizedBox(height: 20),
                const AdminSection(title: 'أدوات'),
                AdminCard(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
                  child: Row(children: [
                    Expanded(
                      child: _Quick(
                        icon: Icons.bar_chart_outlined,
                        label: 'التقارير',
                        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => AdminReports(store: widget.store))),
                      ),
                    ),
                    Expanded(
                      child: _Quick(
                        icon: Icons.history,
                        label: 'السجل',
                        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => AdminActivity(store: widget.store))),
                      ),
                    ),
                    Expanded(
                      child: _Quick(
                        icon: Icons.settings_outlined,
                        label: 'الإعدادات',
                        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => AdminSettingsScreen(store: widget.store))),
                      ),
                    ),
                    Expanded(
                      child: _Quick(
                        icon: Icons.campaign_outlined,
                        label: 'إعلان',
                        onTap: () => showNoticeComposer(context, widget.store, onDone: _load),
                      ),
                    ),
                  ]),
                ),
                const SizedBox(height: 22),
                AdminSection(
                  title: 'بانتظار موافقتك',
                  badge: pending.isEmpty ? null : '${pending.length}',
                ),
                if (pending.isEmpty)
                  AdminCard(
                    child: Row(children: const [
                      Icon(Icons.check_circle_outline, color: AdminColors.green, size: 20),
                      SizedBox(width: 8),
                      Expanded(child: Text('لا يوجد أستاذ في الانتظار.', style: TextStyle(fontSize: 13, color: AdminColors.muted))),
                    ]),
                  )
                else
                  for (final t in pending.take(2))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _PendingCard(
                        teacher: t,
                        busy: busy,
                        onApprove: () => _act(() => widget.store.approveTeacher(t.uid), 'تمت الموافقة'),
                        onReject: () async {
                          if (!await confirmDialog(context, 'رفض حساب ${t.name}؟ يبقى الحساب موقوفا ولا يستطيع الدخول.', ok: 'رفض', danger: true)) return;
                          await _act(() => widget.store.rejectTeacher(t.uid), 'تم الرفض');
                        },
                      ),
                    ),
                const SizedBox(height: 10),
                AdminSection(
                  title: 'إعلانات المنصة',
                  badge: notices.isEmpty ? null : '${notices.length} منشور',
                ),
                if (notices.isEmpty)
                  AdminCard(
                    child: Row(children: const [
                      Icon(Icons.notifications_none, color: AdminColors.muted, size: 20),
                      SizedBox(width: 8),
                      Expanded(child: Text('لا توجد إعلانات بعد.', style: TextStyle(fontSize: 13, color: AdminColors.muted))),
                    ]),
                  )
                else
                  for (final n in notices.take(2))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: NoticeCard(notice: n),
                    ),
                const SizedBox(height: 6),
                AdminPrimaryButton(
                  label: 'إعلان جديد',
                  icon: Icons.add,
                  height: 52,
                  onPressed: () => showNoticeComposer(context, widget.store, onDone: _load),
                ),
                const SizedBox(height: 26),
              ]),
            ),
          ],
        ),
      ]),
    );
  }
}

class _Quick extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _Quick({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(children: [
        Container(
          width: 44,
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: AdminColors.tealBg, borderRadius: BorderRadius.circular(14)),
          child: Icon(icon, color: AdminColors.primary, size: 21),
        ),
        const SizedBox(height: 7),
        Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AdminColors.text)),
      ]),
    );
  }
}

class _Stat extends StatelessWidget {
  final String value, label;
  final IconData icon;
  final Color bg, fg;
  const _Stat({required this.value, required this.label, required this.icon, required this.bg, required this.fg});

  @override
  Widget build(BuildContext context) {
    return AdminCard(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
      child: Row(children: [
        AdminIconTile(icon: icon, bg: bg, fg: fg),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(value, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: AdminColors.text)),
            const SizedBox(height: 2),
            Text(label, style: const TextStyle(fontSize: 12.5, color: AdminColors.muted)),
          ]),
        ),
      ]),
    );
  }
}

class _PendingCard extends StatelessWidget {
  final TeacherRequest teacher;
  final bool busy;
  final VoidCallback onApprove;
  final VoidCallback onReject;
  const _PendingCard({required this.teacher, required this.busy, required this.onApprove, required this.onReject});

  @override
  Widget build(BuildContext context) {
    return AdminCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          AdminAvatar(initial: teacher.name),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(teacher.name.isEmpty ? 'أستاذ' : teacher.name,
                  style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: AdminColors.text)),
              if (teacher.email.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text(teacher.email,
                      textDirection: TextDirection.ltr,
                      textAlign: TextAlign.right,
                      style: const TextStyle(fontSize: 12.5, color: AdminColors.muted)),
                ),
            ]),
          ),
          AdminChip.fresh(),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: AdminPrimaryButton(label: 'قبول', icon: Icons.check, onPressed: busy ? null : onApprove)),
          const SizedBox(width: 10),
          Expanded(child: AdminQuietButton(label: 'رفض', icon: Icons.close, onPressed: busy ? null : onReject)),
        ]),
      ]),
    );
  }
}

/// One platform notice: bell, headline, who it reaches and when.
class NoticeCard extends StatelessWidget {
  final Notice notice;
  final Widget? trailing;
  const NoticeCard({super.key, required this.notice, this.trailing});

  @override
  Widget build(BuildContext context) {
    final sub = [dayLabel(notice.at), 'لكل المنصة'].where((e) => e.isNotEmpty).join(' · ');
    return AdminCard(
      child: Row(children: [
        Container(
          width: 42,
          height: 42,
          alignment: Alignment.center,
          decoration: const BoxDecoration(color: AdminColors.lavender, shape: BoxShape.circle),
          child: const Icon(Icons.notifications_none, color: AdminColors.indigo, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(notice.title.isEmpty ? notice.text : notice.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AdminColors.text)),
            const SizedBox(height: 3),
            Text(notice.title.isEmpty ? sub : notice.text,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12.5, color: AdminColors.muted)),
            if (notice.title.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Text(sub, style: const TextStyle(fontSize: 11.5, color: Color(0xFF94A3B8))),
              ),
          ]),
        ),
        ?trailing,
      ]),
    );
  }
}
