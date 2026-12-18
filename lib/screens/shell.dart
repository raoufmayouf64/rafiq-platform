import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';


import '../app_state.dart';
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
    // His name first, the way the student's head leads with his name and
    // keeps the registration number under it. The name he set on the module
    // is the one the app knows; without it, the address's own first part.
    var name = '';
    try {
      name = context.watch<AppState>().course.profName.trim();
    } catch (_) {
      name = '';
    }
    final mail = (email ?? '').trim();
    if (name.isEmpty && mail.isNotEmpty) name = mail.split('@').first;
    final initial = name.isEmpty ? '?' : name.substring(0, 1).toUpperCase();
    return Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(16, 22, 16, 16),
        // A soft tinted panel instead of a hairline: the identity block reads
        // as the head of the drawer rather than as another list row.
        decoration: BoxDecoration(
          color: AppColors.primary.withValues(alpha: 0.06),
          borderRadius: const BorderRadius.vertical(bottom: Radius.circular(22)),
        ),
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
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(name.isEmpty ? 'أستاذ' : name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                if (mail.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(mail, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: numStyle(size: 12.5, color: AppColors.muted)),
                ],
              ]),
            ),
          ]),
          const SizedBox(height: 12),
          ModulePill(email: email, onClose: () => Navigator.pop(context)),
        ]),
      );
  }

  @override
  Widget build(BuildContext context) {
    void go(VoidCallback f) {
      Navigator.pop(context);
      f();
    }

    return Drawer(
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.horizontal(left: Radius.circular(24))),
      child: SafeArea(
        child: Column(children: [
          _header(context),
          Expanded(
            child: SingleChildScrollView(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const DrawerSection('الأقسام'),
                for (var i = 0; i < 4; i++)
                  DrawerTile(
                    icon: const [
                      Icons.dashboard_outlined,
                      Icons.groups_outlined,
                      Icons.fact_check_outlined,
                      Icons.grade_outlined,
                    ][i],
                    label: const ['الرئيسية', 'الطلبة', 'الحضور', 'النقاط'][i],
                    selected: current == i,
                    onTap: () => go(() => onSelectTab(i)),
                  ),
                const DrawerSection('المقياس'),
                DrawerTile(
                  icon: Icons.groups_2_outlined,
                  label: 'أفواج',
                  onTap: () => go(() => pushApp(context, const GroupsScreen())),
                ),
                DrawerTile(
                  icon: Icons.assignment_outlined,
                  label: 'إدارة البحوث',
                  onTap: () => go(() => pushApp(context, const ResearchMgmtScreen())),
                ),
                DrawerTile(
                  icon: Icons.how_to_reg_outlined,
                  label: 'طلبات الطلبة',
                  onTap: () => go(() => pushApp(context, const RequestsScreen())),
                ),
                DrawerTile(
                  icon: Icons.forum_outlined,
                  label: 'فضاء النقاش',
                  hint: 'نقاش مشترك مع طلبة كل مقياس',
                  onTap: () => go(() => pushApp(context, const SpaceModulesScreen())),
                ),
                DrawerTile(
                  icon: Icons.menu_book_outlined,
                  label: 'التعريف بالمقياس',
                  onTap: () => go(() => pushApp(context, const CourseScreen())),
                ),
                const DrawerSection('الحساب'),
                DrawerTile(
                  icon: Icons.library_books_outlined,
                  label: 'مقاييسي',
                  onTap: () => go(() => pushApp(context, const ModulesScreen())),
                ),
                DrawerTile(
                  icon: Icons.settings_outlined,
                  label: 'الإعدادات',
                  onTap: () => go(() => pushApp(context, SettingsScreen(onSignOut: onSignOut))),
                ),
                const SizedBox(height: 8),
              ]),
            ),
          ),
          if (onSignOut != null) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 4, 10, 10),
              child: DrawerTile(
                icon: Icons.logout,
                label: 'تسجيل الخروج',
                tone: AppColors.bad,
                onTap: () => go(() => onSignOut!()),
              ),
            ),
          ],
        ]),
      ),
    );
  }
}
