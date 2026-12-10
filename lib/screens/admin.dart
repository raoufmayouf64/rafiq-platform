import 'package:material_ui/material_ui.dart';

import '../admin_store.dart';
import '../auth_service.dart';
import 'admin_account.dart';
import 'admin_catalog.dart';
import 'admin_home.dart';
import 'admin_notices.dart';
import 'admin_students.dart';
import 'admin_teachers.dart';
import 'admin_ui.dart';
export 'account_state.dart';

/// The admin area: home, teachers, students, catalog, notices, plus the
/// manager's own account behind the avatar.
class AdminShell extends StatefulWidget {
  final AdminStore store;
  final AuthService service;
  final Account account;
  const AdminShell({super.key, required this.store, required this.service, required this.account});

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  int index = 0;

  void _go(int i) => setState(() => index = i);

  Future<void> _signOutSheet() async {
    final out = await showModalBottomSheet<Object>(
      context: context,
      backgroundColor: AdminColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(widget.account.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text('مدير المنصة', style: TextStyle(fontSize: 12.5, color: AdminColors.muted)),
            const SizedBox(height: 16),
            AdminQuietButton(label: 'حسابي', icon: Icons.person_outline, onPressed: () => Navigator.of(c).pop('account')),
            const SizedBox(height: 10),
            AdminQuietButton(label: 'تسجيل الخروج', icon: Icons.logout, onPressed: () => Navigator.of(c).pop(true)),
          ]),
        ),
      ),
    );
    if (out == 'account') {
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => AdminAccount(store: widget.store, service: widget.service, account: widget.account),
      ));
      return;
    }
    if (out == true) await widget.service.signOut();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AdminColors.bg,
      body: IndexedStack(index: index, children: [
        AdminHome(store: widget.store, account: widget.account, onGoTab: _go, onAvatarTap: _signOutSheet),
        AdminTeachers(store: widget.store, service: widget.service),
        AdminStudents(store: widget.store),
        AdminCatalog(store: widget.store),
        AdminNotices(store: widget.store),
      ]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: _go,
        height: 66,
        backgroundColor: AdminColors.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: AdminColors.primary.withValues(alpha: 0.12),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home, color: AdminColors.primary), label: 'الرئيسية'),
          NavigationDestination(icon: Icon(Icons.groups_outlined), selectedIcon: Icon(Icons.groups, color: AdminColors.primary), label: 'الأساتذة'),
          NavigationDestination(icon: Icon(Icons.school_outlined), selectedIcon: Icon(Icons.school, color: AdminColors.primary), label: 'الطلبة'),
          NavigationDestination(icon: Icon(Icons.menu_book_outlined), selectedIcon: Icon(Icons.menu_book, color: AdminColors.primary), label: 'الكتالوج'),
          NavigationDestination(icon: Icon(Icons.notifications_none), selectedIcon: Icon(Icons.notifications, color: AdminColors.primary), label: 'الإعلانات'),
        ],
      ),
    );
  }
}
