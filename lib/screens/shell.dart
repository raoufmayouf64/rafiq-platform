import 'package:material_ui/material_ui.dart';


import '../theme.dart';
import '../widgets.dart';
import 'attendance.dart';
import 'dashboard.dart';
import 'notice_banner.dart';
import 'grades.dart';
import 'groups_screen.dart';
import 'modules.dart';
import 'discussion_screens.dart';
import 'more.dart';
import 'requests.dart';
import 'research_mgmt.dart';
import 'students.dart';

class TeacherShell extends StatefulWidget {
  final SignOut? onSignOut;
  final String? email;
  final int initial;
  const TeacherShell({super.key, this.onSignOut, this.email, this.initial = 0});

  @override
  State<TeacherShell> createState() => _TeacherShellState();
}

class _TeacherShellState extends State<TeacherShell> {
  late int index = widget.initial;

  TeacherDrawer _drawer(int current) => TeacherDrawer(
        email: widget.email,
        onSignOut: widget.onSignOut,
        current: current,
        onSelectTab: (i) => setState(() => index = i),
      );

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      Scaffold(
        appBar: AppBar(title: const Text('لوحة القيادة')),
        drawer: _drawer(0),
        body: const Column(
          children: [NoticeBanner(), Expanded(child: DashboardScreen())],
        ),
      ),
      StudentsScreen(drawer: _drawer(1)),
      AttendanceScreen(drawer: _drawer(2)),
      GradesScreen(drawer: _drawer(3)),
    ];
    return ExitGuard(
      onBack: () {
        if (index == 0) return false;
        setState(() => index = 0);
        return true;
      },
      child: Scaffold(
      body: IndexedStack(index: index, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (i) => setState(() => index = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.dashboard_outlined), selectedIcon: Icon(Icons.dashboard), label: 'الرئيسية'),
          NavigationDestination(icon: Icon(Icons.groups_outlined), selectedIcon: Icon(Icons.groups), label: 'الطلبة'),
          NavigationDestination(icon: Icon(Icons.fact_check_outlined), selectedIcon: Icon(Icons.fact_check), label: 'الحضور'),
          NavigationDestination(icon: Icon(Icons.grade_outlined), selectedIcon: Icon(Icons.grade), label: 'النقاط'),
        ],
      ),
    ));
  }
}

/// Right-side (RTL start) navigation drawer for the teacher: logo header,
/// the main tabs, course intro, settings, and logout. The bottom bar stays
/// as the primary navigation; the drawer mirrors it and adds the rest.
class TeacherDrawer extends StatelessWidget {
  final String? email;
  final SignOut? onSignOut;
  final int current; // selected tab 0..3
  final ValueChanged<int> onSelectTab;
  const TeacherDrawer({
    super.key,
    this.email,
    this.onSignOut,
    required this.current,
    required this.onSelectTab,
  });

  Widget _header(BuildContext context) {
    final initial = (email ?? '').trim().isEmpty ? '?' : email!.trim().substring(0, 1).toUpperCase();
    return Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 14),
        decoration: BoxDecoration(color: AppColors.surface, border: Border(bottom: BorderSide(color: AppColors.border))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Container(
              width: 56,
              height: 56,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [Color(0xFF06639E), Color(0xFF1AB5A0)]),
              ),
              child: Text(initial, style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: email != null
                  ? Text(email!, maxLines: 1, overflow: TextOverflow.ellipsis, style: numStyle(size: 13.5, color: AppColors.text))
                  : const SizedBox.shrink(),
            ),
          ]),
          const SizedBox(height: 12),
          ModulePill(email: email, onClose: () => Navigator.pop(context)),
        ]),
      );
  }

  @override
  Widget build(BuildContext context) {
    Widget tabTile(int i, IconData icon, String label) => ListTile(
          leading: Icon(icon, color: current == i ? AppColors.primary : AppColors.muted),
          title: Text(label,
              style: TextStyle(
                  fontWeight: current == i ? FontWeight.w700 : FontWeight.w500,
                  color: current == i ? AppColors.primary : AppColors.text)),
          selected: current == i,
          selectedTileColor: AppColors.primary.withValues(alpha: 0.08),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          onTap: () {
            Navigator.pop(context);
            onSelectTab(i);
          },
        );
    return Drawer(
      child: SafeArea(
        child: Column(children: [
          _header(context),
          Expanded(
            child: SingleChildScrollView(
              child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
            child: Column(children: [
              tabTile(0, Icons.dashboard_outlined, 'الرئيسية'),
              tabTile(1, Icons.groups_outlined, 'الطلبة'),
              tabTile(2, Icons.fact_check_outlined, 'الحضور'),
              tabTile(3, Icons.grade_outlined, 'النقاط'),
            ]),
          ),
          const Divider(),
          ListTile(
            leading: Icon(Icons.groups_2_outlined, color: AppColors.primary),
            title: const Text('أفواج'),
            onTap: () {
              Navigator.pop(context);
              pushApp(context, const GroupsScreen());
            },
          ),
          ListTile(
            leading: Icon(Icons.assignment_outlined, color: AppColors.primary),
            title: const Text('إدارة البحوث'),
            onTap: () {
              Navigator.pop(context);
              pushApp(context, const ResearchMgmtScreen());
            },
          ),
          ListTile(
            leading: Icon(Icons.how_to_reg_outlined, color: AppColors.primary),
            title: const Text('طلبات الطلبة'),
            onTap: () {
              Navigator.pop(context);
              pushApp(context, const RequestsScreen());
            },
          ),
          ListTile(
            leading: Icon(Icons.forum_outlined, color: AppColors.primary),
            title: const Text('فضاء النقاش'),
            subtitle: const Text('نقاش مشترك مع طلبة كل مقياس', style: TextStyle(fontSize: 11.5)),
            onTap: () {
              Navigator.pop(context);
              pushApp(context, const SpaceModulesScreen());
            },
          ),
          ListTile(
            leading: Icon(Icons.menu_book_outlined, color: AppColors.primary),
            title: const Text('التعريف بالمقياس'),
            onTap: () {
              Navigator.pop(context);
              pushApp(context, const CourseScreen());
            },
          ),
          ListTile(
            leading: Icon(Icons.library_books_outlined, color: AppColors.primary),
            title: const Text('مقاييسي'),
            onTap: () {
              Navigator.pop(context);
              pushApp(context, const ModulesScreen());
            },
          ),
          ListTile(
            leading: Icon(Icons.settings_outlined, color: AppColors.primary),
            title: const Text('الإعدادات'),
            onTap: () {
              Navigator.pop(context);
              pushApp(context, SettingsScreen(onSignOut: onSignOut));
            },
          ),
              ]),
            ),
          ),
          const Divider(),
          if (onSignOut != null)
            ListTile(
              leading: Icon(Icons.logout, color: AppColors.bad),
              title: Text('تسجيل الخروج', style: TextStyle(color: AppColors.bad)),
              onTap: () async {
                Navigator.pop(context);
                await onSignOut!();
              },
            ),
          const SizedBox(height: 6),
        ]),
      ),
    );
  }
}
