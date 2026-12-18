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
  /// Research PDF submissions by student id (metadata only).
  Map<String, Submission> submissions = {};
  StreamSubscription<Snapshot>? _sub;

  AppState(this.store) {
    _sub = store.watch().listen((s) {
      snap = s;
      loading = false;
      error = null;
      notifyListeners();
      unawaited(refreshPortalStudents());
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

  /// Re-publishes the module after a local edit, in the background. Best
  /// effort: the list is already saved, and a failed publish must not read as
  /// a failed save. The short wait lets the store's own echo land first, so
  /// the published copy carries the edit.
  Future<void> publishQuietly() async {
    await Future<void>.delayed(const Duration(milliseconds: 400));
    try {
      await store.syncPortal(snap);
    } catch (_) {}
    await refreshPortalStudents();
  }

  /// Reloads the submitted research files (teacher side).
  Future<void> refreshSubmissions() async {
    final byReg = await store.listSubmissions(snap.course.portalCode);
    submissions = {
      for (final st in snap.students)
        if (byReg[st.regNo] != null) st.id: byReg[st.regNo]!
    };
    notifyListeners();
  }

  /// The students who joined with the module code and are not on the local
  /// roster yet. They live only in the module's public list, and they are shown
  /// with empty marks so the teacher sees who came in and can remove him.
  List<Student> portalOnly = const [];

  Future<void> refreshPortalStudents() async {
    final code = snap.course.portalCode;
    if (code.isEmpty) {
      if (portalOnly.isNotEmpty) {
        portalOnly = const [];
        notifyListeners();
      }
      return;
    }
    try {
      final rows = await store.listPortalRecords(code);
      final mine = {for (final s in snap.students) Student.regKeyOf(s.regNo)};
      final extra = [
        for (final r in rows)
          if (!mine.contains(Student.regKeyOf(r.regNo))) r
      ];
      final changed = extra.length != portalOnly.length ||
          extra.any((r) => !portalOnly.any((o) => o.regNo == r.regNo));
      portalOnly = extra;
      if (changed) notifyListeners();
    } catch (_) {}
  }

  String get activeModule => store.activeModule;
  Future<List<ModuleInfo>> listModules() => store.listModules();

  /// Switches the whole app to another module. The store re-emits for it.
  Future<void> switchModule(String id) async {
    if (id == store.activeModule) return;
    loading = true;
    submissions = {};
    notifyListeners();
    try {
      await store.switchModule(id);
    } catch (e) {
      loading = false;
      error = e.toString();
      notifyListeners();
    }
  }

  /// Deletes a module. The store refuses when it still has students.
  Future<void> deleteModule(String id) async {
    loading = true;
    submissions = {};
    notifyListeners();
    try {
      await store.deleteModule(id);
    } catch (e) {
      loading = false;
      error = e.toString();
      notifyListeners();
      rethrow;
    }
    loading = false;
    notifyListeners();
  }

  Future<void> addModule({required String name, required String specialty, required String level}) async {
    loading = true;
    submissions = {};
    notifyListeners();
    try {
      await store.addModule(name: name, specialty: specialty, level: level);
    } catch (e) {
      loading = false;
      error = e.toString();
      notifyListeners();
      rethrow;
    }
  }

  Course get course => snap.course;
  List<Student> get students =>
      portalOnly.isEmpty ? snap.students : [...snap.students, ...portalOnly];
  List<Session> get sessions => snap.sessions;

  Future<void> addSession(DateTime date, {List<String> groups = const []}) async {
    // Number from the store's latest committed state, not the widget
    // snapshot: stream delivery can lag a quick succession of adds, and two
    // sessions must never share a number (the register export/import and
    // the grid key on it).
    final cur = await store.watch().first;
    final next = cur.sessions.isEmpty
        ? 1
        : cur.sessions.map((s) => s.number).reduce((a, b) => a > b ? a : b) + 1;
    final d = '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    await store.addSession(Session(id: '', number: next, date: d, groups: groups));
  }

  Future<void> cycleAttendance(String studentId, String sessionId) {
    final cur = Calc.statusOf(snap, studentId, sessionId);
    return store.setAttendance(studentId, sessionId, cur.next);
  }

}
