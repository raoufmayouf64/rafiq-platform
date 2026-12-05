import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'calc.dart';
import 'models.dart';
import 'store.dart';

/// Holds the latest snapshot and forwards actions to the store.
class AppState extends ChangeNotifier {
  final DataStore store;
  Snapshot snap = const Snapshot();
  bool loading = true;
  String? error;
  StreamSubscription<Snapshot>? _sub;

  AppState(this.store) {
    _sub = store.watch().listen((s) {
      snap = s;
      loading = false;
      error = null;
      notifyListeners();
    }, onError: (Object e) {
      loading = false;
      error = e.toString();
      notifyListeners();
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Course get course => snap.course;
  List<Student> get students => snap.students;
  List<Session> get sessions => snap.sessions;

  Future<void> addSession(DateTime date) {
    final next = sessions.isEmpty
        ? 1
        : sessions.map((s) => s.number).reduce((a, b) => a > b ? a : b) + 1;
    final d = '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    return store.addSession(Session(id: '', number: next, date: d));
  }

  Future<void> cycleAttendance(String studentId, String sessionId) {
    final cur = Calc.statusOf(snap, studentId, sessionId);
    return store.setAttendance(studentId, sessionId, cur.next);
  }

  /// Fills a demo class so the app can be explored right away.
  Future<void> loadSample() async {
    final names = [
      ['بن عيسى', 'أمين'], ['حداد', 'سارة'], ['مزيان', 'يوسف'], ['بلقاسم', 'ليلى'],
      ['عمراني', 'كريم'], ['قادري', 'إيمان'], ['شريف', 'رياض'], ['بوزيد', 'نور الهدى'],
      ['رحماني', 'مهدي'], ['سعيدي', 'خديجة'], ['تواتي', 'بلال'], ['لعربي', 'آمال'],
    ];
    final students = <Student>[
      for (var i = 0; i < names.length; i++)
        Student(
          id: '',
          regNo: '2024${(1001 + i)}',
          lastName: names[i][0],
          firstName: names[i][1],
          group: i < 6 ? 'فوج 1' : 'فوج 2',
        )
    ];
    await store.replaceStudents(students, replace: true);
    final now = DateTime.now();
    for (var i = 0; i < 6; i++) {
      await addSession(now.subtract(Duration(days: 7 * (5 - i))));
    }
    await store.saveCourse(course.copyWith(
      name: course.name == 'اسم المقياس' ? 'منهجية البحث العلمي' : course.name,
      level: course.level.isEmpty ? 'السنة الثانية ليسانس' : course.level,
      semester: course.semester.isEmpty ? 'السداسي الثالث' : course.semester,
      unit: course.unit.isEmpty ? 'وحدة التعليم المنهجية' : course.unit,
      hours: course.hours.isEmpty ? '22:30 ساعة' : course.hours,
      coef: course.coef.isEmpty ? '2' : course.coef,
      credit: course.credit.isEmpty ? '4' : course.credit,
      objectives: course.objectives.isEmpty
          ? const ['اكتساب أدوات البحث العلمي', 'إعداد بحث منظم ومنهجي']
          : course.objectives,
      axes: course.axes.isEmpty
          ? const ['مدخل إلى البحث العلمي', 'صياغة الإشكالية والفرضيات', 'جمع المراجع وتوثيقها']
          : course.axes,
    ));
  }
}
