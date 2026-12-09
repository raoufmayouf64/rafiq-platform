import 'package:material_ui/material_ui.dart';

import '../admin_store.dart';
import '../widgets.dart';
import 'admin_home.dart';
import 'admin_ui.dart';

/// The notices tab: everything published, newest first, with a delete.
class AdminNotices extends StatefulWidget {
  final AdminStore store;
  const AdminNotices({super.key, required this.store});

  @override
  State<AdminNotices> createState() => _AdminNoticesState();
}

class _AdminNoticesState extends State<AdminNotices> {
  List<Notice> notices = const [];
  bool busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final n = await widget.store.notices();
      if (mounted) setState(() => notices = n);
    } catch (_) {}
  }

  Future<void> _delete(Notice n) async {
    if (!await confirmDialog(context, 'حذف هذا الإعلان من المنصة؟', ok: 'حذف', danger: true)) return;
    setState(() => busy = true);
    try {
      await widget.store.deleteNotice(n.id);
      await _load();
    } catch (_) {
      if (mounted) toast(context, 'تعذر الحذف. تحقق من الاتصال.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _load,
      child: Stack(children: [
        const AdminHeader(
          title: 'الإعلانات',
          subtitle: 'إعلان لكل المنصة',
          initial: 'ن',
          height: 148,
        ),
        ListView(
          padding: EdgeInsets.zero,
          children: [
            const SizedBox(height: 150),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: AdminPrimaryButton(
                label: 'إعلان جديد',
                icon: Icons.add,
                height: 50,
                onPressed: () => showNoticeComposer(context, widget.store, onDone: _load),
              ),
            ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: notices.isEmpty
                  ? const AdminCard(
                      child: Row(children: [
                        Icon(Icons.notifications_none, color: AdminColors.muted, size: 20),
                        SizedBox(width: 8),
                        Expanded(child: Text('لا توجد إعلانات بعد.', style: TextStyle(fontSize: 13, color: AdminColors.muted))),
                      ]),
                    )
                  : Column(
                      children: [
                        for (final n in notices)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: NoticeCard(
                              notice: n,
                              trailing: IconButton(
                                tooltip: 'حذف',
                                onPressed: busy ? null : () => _delete(n),
                                icon: const Icon(Icons.delete_outline, size: 20, color: Color(0xFF94A3B8)),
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
