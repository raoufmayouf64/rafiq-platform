import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import 'attendance.dart';
import 'dashboard.dart';
import 'grades.dart';
import 'more.dart';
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
        body: const DashboardScreen(),
      ),
      StudentsScreen(drawer: _drawer(1)),
      AttendanceScreen(drawer: _drawer(2)),
      GradesScreen(drawer: _drawer(3)),
    ];
    return Scaffold(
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
    );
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
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF06639E), Color(0xFF0A7BA6), Color(0xFF1AB5A0)],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
                child: Image.asset('assets/logo.png', height: 52),
              ),
              const SizedBox(height: 12),
              const Text('الرفيق',
                  style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700)),
              const Text('نظام المتابعة البيداغوجية',
                  style: TextStyle(color: Colors.white70, fontSize: 12)),
              if (email != null) ...[
                const SizedBox(height: 6),
                Text(email!, style: numStyle(size: 12, color: Colors.white70)),
              ],
            ]),
          ),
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
            leading: const Icon(Icons.assignment_outlined, color: AppColors.primary),
            title: const Text('إدارة البحوث'),
            onTap: () {
              Navigator.pop(context);
              Navigator.push(context, MaterialPageRoute(builder: (_) => const ResearchMgmtScreen()));
            },
          ),
          ListTile(
            leading: const Icon(Icons.menu_book_outlined, color: AppColors.primary),
            title: const Text('التعريف بالمقياس'),
            onTap: () {
              Navigator.pop(context);
              Navigator.push(context, MaterialPageRoute(builder: (_) => const CourseScreen()));
            },
          ),
          ListTile(
            leading: const Icon(Icons.settings_outlined, color: AppColors.primary),
            title: const Text('الإعدادات'),
            onTap: () {
              Navigator.pop(context);
              Navigator.push(context, MaterialPageRoute(builder: (_) => SettingsScreen(onSignOut: onSignOut)));
            },
          ),
              ]),
            ),
          ),
          const Divider(),
          if (onSignOut != null)
            ListTile(
              leading: const Icon(Icons.logout, color: AppColors.bad),
              title: const Text('تسجيل الخروج', style: TextStyle(color: AppColors.bad)),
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
