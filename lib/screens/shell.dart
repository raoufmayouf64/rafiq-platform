import 'dart:async';
import 'about.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';


import '../app_state.dart';
import '../theme.dart';
import '../widgets.dart';
import '../design_system.dart';
import 'attendance.dart';
import 'dashboard.dart';
import 'notice_banner.dart';
import 'grades.dart';
import 'groups_screen.dart';
import 'modules.dart';
import 'discussion_screens.dart';
import 'change_log_screen.dart';
import 'exams_screen.dart';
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
  bool _adopted = false;

  /// A student who joins with the code is in the module already: this puts him
  /// in the teacher's own list once, so his row is there for attendance and
  /// marks without the teacher pressing anything.
  void _adoptJoined(AppState app) {
    if (_adopted || app.course.portalCode.isEmpty) return;
    _adopted = true;
    unawaited(app.store.adoptJoinedStudents(app.course).catchError((Object _) => 0));
  }

  TeacherDrawer _drawer(int current) => TeacherDrawer(
        email: widget.email,
        onSignOut: widget.onSignOut,
        current: current,
        onSelectTab: (i) => setState(() => index = i),
      );

  @override
  Widget build(BuildContext context) {
    _adoptJoined(context.watch<AppState>());
    final pages = <Widget>[
      Scaffold(
        appBar: AppBar(title: const Text('لوحة القيادة')),
        drawer: _drawer(0),
        body: const Column(
          children: [OfflineStrip(), NoticeBanner(), Expanded(child: DashboardScreen())],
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
          NavigationDestination(icon: Icon(Icons.grade_outlined), selectedIcon: Icon(Icons.grade), label: 'علامة المراقبة المستمرة'),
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
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // The app's own mark, top of the sheet.
        Align(
          alignment: AlignmentDirectional.topStart,
          child: Image.asset('assets/logo.png', height: 56, fit: BoxFit.contain),
        ),
        const SizedBox(height: 14),
        // The name keeps its room: it sits on one line whenever it fits and
        // the role pill follows it; it only wraps when the name is genuinely
        // wider than the sheet.
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Flexible(
              child: Text(name.isEmpty ? 'أستاذ' : name,
                  softWrap: true,
                  style: TextStyle(
                      fontFamily: Ds.fontFamily,
                      fontSize: 18,
                      height: 1.3,
                      fontWeight: FontWeight.w800,
                      color: Ds.ink)),
            ),
            const SizedBox(width: 8),
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
                decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.10),
                    borderRadius: const BorderRadius.all(Ds.rPill)),
                child: Text('أستاذ',
                    style: TextStyle(
                        fontFamily: Ds.fontFamily,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primary)),
              ),
            ),
          ]),
        ),
        const SizedBox(height: 8),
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
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Container(height: 1, color: Ds.line),
          ),
          Expanded(
            child: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 8),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  for (var i = 0; i < 4; i++)
                    DrawerTile(
                      icon: const [
                        Icons.dashboard_outlined,
                        Icons.groups_outlined,
                        Icons.fact_check_outlined,
                        Icons.grade_outlined,
                      ][i],
                      label: const ['الرئيسية', 'الطلبة', 'الحضور', 'علامة المراقبة المستمرة'][i],
                      selected: current == i,
                      divider: true,
                      onTap: () => go(() => onSelectTab(i)),
                    ),
                  DrawerTile(
                    icon: Icons.event_note_outlined,
                    label: 'برمجة الامتحانات',
                    hint: 'التاريخ والوقت والقاعة',
                    divider: true,
                    onTap: () => go(() => pushApp(context, const ExamsScreen())),
                  ),
                  DrawerTile(
                    icon: Icons.history,
                    label: 'سجل التغييرات',
                    hint: 'كل ما تغيّر في المقياس، ومن غيّره',
                    divider: true,
                    onTap: () => go(() => pushApp(context, const ChangeLogScreen())),
                  ),
                  DrawerTile(
                    icon: Icons.groups_2_outlined,
                    label: 'أفواج',
                    divider: true,
                    onTap: () => go(() => pushApp(context, const GroupsScreen())),
                  ),
                  DrawerTile(
                    icon: Icons.assignment_outlined,
                    label: 'إدارة البحوث',
                    divider: true,
                    onTap: () => go(() => pushApp(context, const ResearchMgmtScreen())),
                  ),
                  DrawerTile(
                    icon: Icons.forum_outlined,
                    label: 'فضاء النقاش',
                    hint: 'نقاش مشترك مع طلبة كل مقياس',
                    divider: true,
                    onTap: () => go(() => pushApp(context, const SpaceModulesScreen())),
                  ),
                  DrawerTile(
                    icon: Icons.menu_book_outlined,
                    label: 'التعريف بالمقياس',
                    divider: true,
                    onTap: () => go(() => pushApp(context, const CourseScreen())),
                  ),
                  DrawerTile(
                    icon: Icons.library_books_outlined,
                    label: 'مقاييسي',
                    divider: true,
                    onTap: () => go(() => pushApp(context, const ModulesScreen())),
                  ),
                  DrawerTile(
                    icon: Icons.settings_outlined,
                    label: 'الإعدادات',
                    divider: true,
                    onTap: () => go(() => pushApp(context, SettingsScreen(onSignOut: onSignOut))),
                  ),
                  DrawerTile(
                    icon: Icons.info_outline,
                    label: 'حول التطبيق',
                    divider: false,
                    onTap: () => go(() => pushApp(context, const AboutScreen())),
                  ),
                ]),
              ),
            ),
          ),
          if (onSignOut != null) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Container(height: 1, color: Ds.line),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 12),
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
