import 'package:material_ui/material_ui.dart';

import 'attendance.dart';
import 'dashboard.dart';
import 'grades.dart';
import 'more.dart';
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

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      Scaffold(appBar: AppBar(title: const Text('لوحة القيادة')), body: const DashboardScreen()),
      const StudentsScreen(),
      const AttendanceScreen(),
      const GradesScreen(),
      MoreScreen(onSignOut: widget.onSignOut, email: widget.email),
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
          NavigationDestination(icon: Icon(Icons.more_horiz), selectedIcon: Icon(Icons.more_horiz), label: 'المزيد'),
        ],
      ),
    );
  }
}
