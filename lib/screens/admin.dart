import 'package:material_ui/material_ui.dart';

import '../admin_store.dart';
import '../auth_service.dart';
import '../brand.dart';
import '../theme.dart';
import 'admin_catalog.dart';
import 'admin_home.dart';
import 'admin_notices.dart';
import 'admin_teachers.dart';
import 'admin_ui.dart';

/// A teacher who signed up and waits for an admin. Nothing of his works yet.
class PendingApprovalScreen extends StatelessWidget {
  final AuthService service;
  final Account account;
  const PendingApprovalScreen({super.key, required this.service, required this.account});

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.surface,
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const Icon(Icons.hourglass_top_outlined, size: 56, color: Brand.teal),
                  const SizedBox(height: 14),
                  const Text('بانتظار موافقة الإدارة',
                      textAlign: TextAlign.center, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 10),
                  Text(
                    'حسابك أُنشئ، لكنه يحتاج موافقة إدارة المنصة قبل أن يُفتح. ستُفتح تلقائياً بعد الموافقة.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.muted, height: 1.6),
                  ),
                  const SizedBox(height: 8),
                  Text(account.name, textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted, fontSize: 13)),
                  const SizedBox(height: 20),
                  TextButton(onPressed: service.signOut, child: const Text('تسجيل الخروج')),
                ]),
              ),
            ),
          ),
        ),
      );
}

/// A suspended account: it keeps its data but cannot be used.
class SuspendedScreen extends StatelessWidget {
  final AuthService service;
  final Account account;
  const SuspendedScreen({super.key, required this.service, required this.account});

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.surface,
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Icon(Icons.block_outlined, size: 56, color: AppColors.bad),
                  const SizedBox(height: 14),
                  const Text('الحساب موقوف',
                      textAlign: TextAlign.center, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 10),
                  Text('أوقف مدير المنصة هذا الحساب. بياناتك محفوظة، ولا يمكن استعمال الحساب حتى يُعاد تفعيله.',
                      textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted, height: 1.6)),
                  const SizedBox(height: 20),
                  TextButton(onPressed: service.signOut, child: const Text('تسجيل الخروج')),
                ]),
              ),
            ),
          ),
        ),
      );
}

/// The admin area: home, teachers, catalog, notices.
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
    final out = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(widget.account.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            const Text('مدير المنصة', style: TextStyle(fontSize: 12.5, color: AdminColors.muted)),
            const SizedBox(height: 16),
            AdminQuietButton(label: 'تسجيل الخروج', icon: Icons.logout, onPressed: () => Navigator.of(c).pop(true)),
          ]),
        ),
      ),
    );
    if (out == true) await widget.service.signOut();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AdminColors.bg,
      body: IndexedStack(index: index, children: [
        AdminHome(store: widget.store, account: widget.account, onGoTab: _go, onAvatarTap: _signOutSheet),
        AdminTeachers(store: widget.store),
        AdminCatalog(store: widget.store),
        AdminNotices(store: widget.store),
      ]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: _go,
        height: 66,
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        indicatorColor: AdminColors.primary.withValues(alpha: 0.12),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home, color: AdminColors.primary), label: 'الرئيسية'),
          NavigationDestination(icon: Icon(Icons.groups_outlined), selectedIcon: Icon(Icons.groups, color: AdminColors.primary), label: 'الأساتذة'),
          NavigationDestination(icon: Icon(Icons.menu_book_outlined), selectedIcon: Icon(Icons.menu_book, color: AdminColors.primary), label: 'الكتالوج'),
          NavigationDestination(icon: Icon(Icons.notifications_none), selectedIcon: Icon(Icons.notifications, color: AdminColors.primary), label: 'الإعلانات'),
        ],
      ),
    );
  }
}
