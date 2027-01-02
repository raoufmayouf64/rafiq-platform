import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../scope.dart';
import '../app_state.dart';
import '../excel_io.dart';
import '../models.dart';
import '../structure.dart';
import '../theme.dart';
import '../widgets.dart';

/// One group of the module's roster. The key is normalised so «فوج 1»، «1»
/// و«فوج1» are one group; an empty key is the students with no group at all.
class GroupBucket {
  final String key;
  final String label;
  final List<Student> students;
  const GroupBucket(this.key, this.label, this.students);
  int get count => students.length;
}

/// Key a single student belongs to: his group reduced to its number the same
/// way the app reduces a year, so «فوج 1»، «1» و«فوج1» are one group, or ''
/// when he has no group at all.
String groupKeyOf(Student s) => studentGroupKeyOf(s.group);

/// The title on a group's card. A bare number becomes «فوج 1», which is what
/// the teacher says in class; a name he typed himself, «فوج 7 · مجموعة 2» or
/// «G1», is kept word for word; and the students with no group get their own.
String groupCardLabel(String key, String stored) {
  if (key.isEmpty) return 'بلا فوج';
  final s = stored.trim();
  if (s.isEmpty) return 'فوج $key';
  if (s.contains('فوج')) return s;
  if (RegExp(r'^\d+$').hasMatch(s)) return 'فوج $s';
  return s;
}

/// Groups the roster by group, unassigned last, so the cards always add up to
/// the same number the dashboard shows.
List<GroupBucket> groupBuckets(List<Student> students) {
  final lists = <String, List<Student>>{};
  final labels = <String, String>{};
  for (final s in students) {
    final k = groupKeyOf(s);
    lists.putIfAbsent(k, () => <Student>[]).add(s);
    final label = s.group.trim();
    if (label.isNotEmpty && (labels[k] == null || label.length > labels[k]!.length)) {
      labels[k] = label;
    }
  }
  // Every card names its group with the word: a row that stored a bare «1»
  // (an import, or a student who joined by code) reads «فوج 1», while a label
  // the teacher typed himself, «فوج 7 · مجموعة 2», stays as he wrote it.
  final out = <GroupBucket>[
    for (final e in lists.entries)
      GroupBucket(e.key, groupCardLabel(e.key, labels[e.key] ?? ''), e.value),
  ]..sort((a, b) {
      if (a.key.isEmpty) return 1;
      if (b.key.isEmpty) return -1;
      final na = int.tryParse(a.key), nb = int.tryParse(b.key);
      if (na != null && nb != null) return na.compareTo(nb);
      return a.key.compareTo(b.key);
    });
  return out;
}

class StudentsScreen extends StatefulWidget {
  final Widget? drawer;
  const StudentsScreen({super.key, this.drawer});
  @override
  State<StudentsScreen> createState() => _StudentsScreenState();
}

class _StudentsScreenState extends State<StudentsScreen> {
  String q = '';
  /// The students who joined the module with its code and are not in the list
  /// yet. Adding one writes his row and his record, which is what attendance
  /// and marks hang on.
  List<Joiner> joiners = const [];
  bool busy = false;
  /// null shows the group cards; 'all' shows every student; any other value is
  /// a [groupKeyOf] key, with '' for the students who have no group.
  String? groupKey;

  Future<void> _import(AppState app) async {
    final f = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: ['xlsx']);
    if (f == null || f.path == null) return;
    final parsed = parseStudents(await File(f.path!).readAsBytes());
    final list = parsed.students;
    if (!mounted) return;
    if (list.isEmpty) {
      toast(context, 'لم أجد طلبة في الملف. الأعمدة: رقم التسجيل، اللقب، الاسم، الفوج (مطلوب).');
      return;
    }
    if (parsed.skippedNoGroup > 0) {
      toast(context, 'تم تجاهل ${parsed.skippedNoGroup} سطراً بلا فوج. الفوج مطلوب لكل طالب.');
    }
    // Duplicates are reported, never silently merged: the same registration
    // number twice, or the same name in the same group.
    final seenReg = <String>{};
    final seenName = <String>{};
    var dupReg = 0, dupName = 0;
    for (final st in list) {
      final rk = Student.regKeyOf(st.regNo);
      if (rk.isNotEmpty && !seenReg.add(rk)) dupReg++;
      final nk = '${Student.normKey('${st.firstName} ${st.lastName}')}|${Student.groupKey(st.group)}';
      if (Student.normKey(st.firstName).isNotEmpty && !seenName.add(nk)) dupName++;
    }
    if (dupReg > 0 || dupName > 0) {
      toast(context, 'في الملف تكرار: $dupReg برقم تسجيل مكرر و$dupName باسم مكرر داخل نفس الفوج. راجعهم قبل الحفظ.');
    }
    final buckets = groupBuckets(list);
    final preview = buckets.length <= 5
        ? buckets.map((b) => '${b.label}: ${b.count}').join(' · ')
        : '${buckets.length} فوجاً';
    final mode = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('استيراد ${list.length} طالب'),
        content: Text('إضافة إلى القائمة الحالية أم استبدالها؟ الاستبدال يحذف الحضور والنقاط الحالية.\n\nالأفواج: $preview'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('إلغاء')),
          TextButton(onPressed: () => Navigator.pop(c, 'add'), child: const Text('إضافة')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.bad),
            onPressed: () => Navigator.pop(c, 'replace'),
            child: const Text('استبدال'),
          ),
        ],
      ),
    );
    if (mode == null) return;
    await app.store.replaceStudents(list, replace: mode == 'replace');
    unawaited(app.publishQuietly());
    if (mounted) toast(context, 'تم استيراد ${list.length} طالب');
  }

  Future<void> _confirmDelete(BuildContext c, AppState app, Student st) async {
    if (!await confirmDialog(c, 'حذف ${st.fullName} مع حضوره ونقاطه؟', ok: 'حذف', danger: true)) return;
    unawaited(app.store.deleteStudent(st.id).then((_) {
      unawaited(app.publishQuietly());
      if (mounted) toast(context, 'تم حذف الطالب');
    }).catchError((Object e) {
      if (mounted) toast(context, _writeErrorText('حذف الطالب', e));
    }));
  }

  /// Human-readable save/delete failure, shown after the sheet has closed.
  String _writeErrorText(String action, Object e) {
    if (e is FirebaseException) {
      switch (e.code) {
        case 'permission-denied':
          return 'رفض الخادم $action: لا تملك الصلاحية (permission-denied).';
        case 'unavailable':
        case 'network-request-failed':
          return 'تعذر $action: لا يوجد اتصال بالخادم. تحقق من الإنترنت.';
        default:
          return 'تعذر $action (${e.code}).';
      }
    }
    return 'تعذر $action (${e.runtimeType}).';
  }

  Future<void> _edit(BuildContext context, AppState app, Student? st) async {
    final reg = TextEditingController(text: st?.regNo ?? '');
    final last = TextEditingController(text: st?.lastName ?? '');
    final first = TextEditingController(text: st?.firstName ?? '');
    final grp = TextEditingController(text: st?.group ?? '');
    final spec = TextEditingController(text: st?.specialty ?? '');
    final yr = TextEditingController(text: st?.year ?? '');
    final email = TextEditingController(text: st?.email ?? '');
    final phone = TextEditingController(text: st?.phone ?? '');
    final formKey = GlobalKey<FormState>();
    final branchGroups = StructureSource.cached?.groupsOf(app.course.specialtyId) ?? const <String>[];
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      builder: (c) => Padding(
        padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(c).viewInsets.bottom),
        child: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(st == null ? 'إضافة طالب' : 'تعديل طالب',
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              TextFormField(
                controller: reg,
                decoration: const InputDecoration(labelText: 'رقم التسجيل'),
                validator: (v) => (v ?? '').trim().isEmpty ? 'مطلوب' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: last,
                decoration: const InputDecoration(labelText: 'اللقب'),
                validator: (v) => (v ?? '').trim().isEmpty ? 'مطلوب' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: first,
                decoration: const InputDecoration(labelText: 'الاسم'),
                validator: (v) => (v ?? '').trim().isEmpty ? 'مطلوب' : null,
              ),
              const SizedBox(height: 10),
              // The group is not typed here: it comes from the branch's own list
              // when the structure has one, and the student picks his at sign-up.
              if (branchGroups.isNotEmpty)
                DropdownButtonFormField<String>(
                  initialValue: branchGroups.contains(grp.text) ? grp.text : null,
                  decoration: const InputDecoration(labelText: 'الفوج'),
                  items: [for (final g in branchGroups) DropdownMenuItem(value: g, child: Text(g))],
                  onChanged: (v) => grp.text = v ?? '',
                  validator: (v) => (v ?? '').trim().isEmpty ? 'مطلوب' : null,
                )
              else
                TextFormField(
                  controller: grp,
                  decoration: const InputDecoration(labelText: 'الفوج', hintText: 'مثال: 1'),
                  validator: (v) => (v ?? '').trim().isEmpty ? 'مطلوب' : null,
                ),
              const SizedBox(height: 10),
              TextFormField(controller: spec, decoration: const InputDecoration(labelText: 'التخصص')),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: kYears.contains(yr.text) ? yr.text : null,
                decoration: const InputDecoration(labelText: 'السنة'),
                items: [for (final y in kYears) DropdownMenuItem(value: y, child: Text(y))],
                onChanged: (v) => yr.text = v ?? '',
              ),
              const SizedBox(height: 10),
              TextFormField(
                  controller: email,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'البريد (اختياري)')),
              const SizedBox(height: 10),
              TextFormField(
                  controller: phone,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'الهاتف (اختياري)')),
              const SizedBox(height: 16),
              Row(children: [
                if (st != null)
                  TextButton(
                    style: TextButton.styleFrom(foregroundColor: AppColors.bad),
                    onPressed: () async {
                      if (!await confirmDialog(c, 'حذف ${st.fullName} مع حضوره ونقاطه؟', ok: 'حذف', danger: true)) return;
                      if (c.mounted) Navigator.pop(c);
                      // Fire-and-report: the stream removes the row locally at
                      // once; a server rejection is surfaced as a message
                      // instead of hanging the sheet.
                      unawaited(app.store.deleteStudent(st.id).then((_) {
                        unawaited(app.publishQuietly());
                      }).catchError((Object e) {
                        if (mounted) toast(this.context, _writeErrorText('حذف الطالب', e));
                      }));
                    },
                    child: const Text('حذف'),
                  ),
                const Spacer(),
                TextButton(onPressed: () => Navigator.pop(c), child: const Text('إلغاء')),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: () {
                    if (!formKey.currentState!.validate()) return;
                    final s = Student(
                      id: st?.id ?? '',
                      regNo: reg.text.trim(),
                      lastName: last.text.trim(),
                      firstName: first.text.trim(),
                      group: grp.text.trim(),
                      specialty: spec.text.trim(),
                      year: yr.text.trim(),
                      email: email.text.trim(),
                      phone: phone.text.trim(),
                    );
                    Navigator.pop(c);
                    // Don't await the server ack here: on a slow connection
                    // it can pend for a long time and the sheet looks stuck.
                    // Firestore shows the write locally right away through
                    // the stream, and a rejection is reported as a message.
                    unawaited(app.store.saveStudent(s).then((_) {
                      unawaited(app.publishQuietly());
                      if (mounted) toast(this.context, 'تم حفظ الطالب');
                    }).catchError((Object e) {
                      if (mounted) toast(this.context, _writeErrorText('حفظ الطالب', e));
                    }));
                  },
                  child: const Text('حفظ'),
                ),
              ]),
            ]),
          ),
        ),
      ),
    );
  }


  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _loadJoiners();
  }

  Future<void> _loadJoiners() async {
    final app = context.read<AppState>();
    final code = app.course.portalCode;
    if (code.isEmpty) return;
    try {
      final list = await app.store.listJoiners(code);
      if (mounted) setState(() => joiners = list);
    } catch (_) {
      if (mounted) setState(() => joiners = const []);
    }
  }

  Future<void> _addJoiner(AppState app, Joiner j, String group) async {
    final st = studentFromJoiner(j, group: group, specialty: app.course.specialty, year: app.course.level);
    await app.store.saveStudent(st);
    final list = [...app.students, st];
    await app.store.syncStudent(
      Snapshot(
        course: app.course,
        students: list,
        sessions: app.view.sessions,
        attendance: app.view.attendance,
        grades: app.view.grades,
      ),
      st,
    );
  }

  Future<void> _addOne(AppState app, Joiner j) async {
    final picked = await _pickGroup(
      title: 'فوج ${j.name.isEmpty ? j.reg : j.name}',
      note: 'اختر الفوج الذي يدخل به قائمتك. من تلك اللحظة يصبح لحضوره ونقاطه مكان.',
      groups: _groupChoices(app),
    );
    if (picked == null || !mounted) return;
    setState(() => busy = true);
    try {
      await _addJoiner(app, j, picked);
      if (mounted) toast(context, 'أُضيف ${j.name.isEmpty ? j.reg : j.name} إلى قائمتك');
    } catch (_) {
      if (mounted) toast(context, 'تعذرت الإضافة. تحقق من الاتصال ثم أعد المحاولة.');
    } finally {
      if (mounted) setState(() => busy = false);
      _loadJoiners();
    }
  }

  Future<void> _addAll(AppState app) async {
    if (joiners.isEmpty) return;
    final picked = await _pickGroup(
      title: 'أضف ${joiners.length} إلى قائمتك',
      note: 'سيُضافون كلهم إلى هذا الفوج. تقدر تصحح فوج أي واحد من هنا بعد ذلك.',
      groups: _groupChoices(app),
    );
    if (picked == null || !mounted) return;
    setState(() => busy = true);
    var done = 0;
    try {
      for (final j in joiners) {
        try {
          await _addJoiner(app, j, picked);
          done++;
        } catch (_) {
          // one failure must not stop the rest
        }
      }
      if (mounted) {
        toast(context, done == joiners.length
            ? 'أُضيف $done إلى قائمتك'
            : 'أُضيف $done من ${joiners.length}. الباقي لم يُضف، أعد المحاولة.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
      _loadJoiners();
    }
  }

  /// The groups a student can be put in: the roster's own groups, then the
  /// structure's for this specialty. «بلا فوج» is a real choice for a student
  /// whose group the teacher does not know yet.
  List<String> _groupChoices(AppState app) {
    final out = <String>[];
    void add(String g) {
      final t = g.trim();
      if (t.isNotEmpty && !out.contains(t)) out.add(t);
    }

    for (final s in app.students) {
      add(s.group);
    }
    final st = StructureSource.cached;
    if (st != null) {
      for (final g in st.groupsOf(app.course.specialtyId)) {
        add(g);
      }
    }
    if (out.isEmpty) out.add('فوج 1');
    return out;
  }

  Future<String?> _pickGroup({required String title, required String note, required List<String> groups}) {
    String picked = groups.isEmpty ? '' : groups.first;
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (c) => StatefulBuilder(
        builder: (c, setSheet) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Expanded(
                  child: Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                ),
                IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(c)),
              ]),
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(note, style: TextStyle(color: AppColors.muted, fontSize: 12.5)),
              ),
              Flexible(
                child: ListView(shrinkWrap: true, children: [
                  for (final g in ['', ...groups])
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => setSheet(() => picked = g),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          decoration: BoxDecoration(
                            color: picked == g ? AppColors.primary.withValues(alpha: 0.10) : AppColors.surface,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                                color: picked == g ? AppColors.primary : AppColors.muted.withValues(alpha: 0.35)),
                          ),
                          child: Row(children: [
                            Expanded(
                              child: Text(g.isEmpty ? 'بلا فوج' : g,
                                  style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: picked == g ? FontWeight.w800 : FontWeight.w600,
                                      color: picked == g ? AppColors.primary : null)),
                            ),
                            if (picked == g) Icon(Icons.check_circle, size: 18, color: AppColors.primary),
                          ]),
                        ),
                      ),
                    ),
                ]),
              ),
              const SizedBox(height: 6),
              FilledButton(
                onPressed: () => Navigator.pop(c, picked),
                child: const Text('أضف'),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  /// The students who joined with the code, above the roster: they see the
  /// module already, and one tap gives them a row here.
  Widget _joinersSection(AppState app) {
    if (joiners.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Icon(Icons.person_add_alt_1_outlined, size: 20, color: AppColors.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Text('انضموا بالرمز (${joiners.length})',
                  style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
            ),
          ]),
          const SizedBox(height: 6),
          Text('فتحوا المقياس برمزه. «أضف» ينشئ سجلهم هنا فيظهر حضورهم ونقاطهم عندهم.',
              style: TextStyle(color: AppColors.muted, fontSize: 12.5)),
          const SizedBox(height: 10),
          if (joiners.length > 1)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: FilledButton.icon(
                onPressed: busy ? null : () => _addAll(app),
                icon: const Icon(Icons.group_add_outlined, size: 18),
                label: Text('أضف الكل (${joiners.length})'),
              ),
            ),
          for (final j in joiners)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(j.name.isEmpty ? 'طالب' : j.name,
                        style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700)),
                    Text('رقم التسجيل: ${j.reg}', style: numStyle(size: 12.5, color: AppColors.muted)),
                  ]),
                ),
                FilledButton(
                  onPressed: busy ? null : () => _addOne(app, j),
                  child: const Text('أضف'),
                ),
              ]),
            ),
        ]),
      ),
    ]);
  }

  @override

  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final buckets = groupBuckets(app.students);
    final open = groupKey;
    final current = open == null || open == 'all'
        ? null
        : buckets.where((b) => b.key == open).cast<GroupBucket?>().firstOrNull;
    final list = app.students.where((s) {
      if (open != null && open != 'all' && groupKeyOf(s) != open) return false;
      if (q.isEmpty) return true;
      return s.fullName.contains(q) || s.regNo.contains(q);
    }).toList();
    // When more than one group is on screen, every student sits under his
    // group's heading. One group open means the heading would repeat the
    // title, so it is left out.
    final shown = groupBuckets(list);
    final rows = <Object>[];
    for (final b in shown) {
      if (shown.length > 1) rows.add(b);
      rows.addAll(b.students);
    }
    return Scaffold(
      drawer: widget.drawer,
      appBar: AppBar(
        leading: open == null
            ? null
            : IconButton(
                tooltip: 'كل الأفواج',
                icon: const Icon(Icons.arrow_back),
                onPressed: () => setState(() {
                  groupKey = null;
                  q = '';
                }),
              ),
        title: Text(open == null ? 'الطلبة' : (open == 'all' ? 'كل الطلبة' : (current?.label ?? 'بلا فوج'))),
        actions: [
          IconButton(
            tooltip: 'استيراد Excel',
            icon: const Icon(Icons.upload_file_outlined),
            onPressed: () => _import(app),
          ),
          IconButton(
            tooltip: 'تصدير Excel',
            icon: const Icon(Icons.download_outlined),
            onPressed: () => shareBytes(studentsXlsx(app.view), 'students.xlsx'),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        onPressed: () => _edit(context, app, null),
        child: const Icon(Icons.add),
      ),
      body: app.loading
          ? const LoadingList()
          : Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
                child: TextField(
                  onChanged: (v) => setState(() => q = v.trim()),
                  decoration: InputDecoration(
                    hintText: 'بحث بالاسم أو رقم التسجيل',
                    prefixIcon: const Icon(Icons.search, size: 20),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: AppColors.border),
                    ),
                  ),
                ),
              ),
              if (open == null)
                Expanded(
                  child: app.students.isEmpty && joiners.isEmpty
                      ? EmptyState(
                          icon: Icons.groups_outlined,
                          text: 'لا يوجد طلبة بعد. أضف طالباً أو استورد ملف Excel.',
                        )
                      : ListView(
                          padding: const EdgeInsets.fromLTRB(14, 4, 14, 90),
                          children: [
                            _joinersSection(app),
                            if (app.students.isEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text('قائمتك فارغة بعد. أضف طالباً بزر + أو استورد ملف Excel.',
                                    style: TextStyle(color: AppColors.muted, fontSize: 12.5)),
                              )
                            else ...[
                            _AllCard(total: app.students.length, onTap: () => setState(() => groupKey = 'all')),
                            const SizedBox(height: 12),
                            GridView(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 2,
                                mainAxisSpacing: 12,
                                crossAxisSpacing: 12,
                                mainAxisExtent: 104,
                              ),
                              children: [
                                for (final b in buckets)
                                  _GroupCard(
                                    bucket: b,
                                    onTap: () => setState(() {
                                      groupKey = b.key;
                                      q = '';
                                    }),
                                  ),
                              ],
                            ),
                            ],
                          ],
                        ),
                )
              else
              Expanded(
                child: app.students.isEmpty
                    ? EmptyState(
                        icon: Icons.groups_outlined,
                        text: 'لا يوجد طلبة بعد. أضف طالباً أو استورد ملف Excel.',
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(14, 4, 14, 96),
                        itemCount: rows.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (c, i) {
                          final row = rows[i];
                          if (row is GroupBucket) return GroupHeading(bucket: row);
                          final s = row as Student;
                          return InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () => _edit(context, app, s),
                            child: Container(
                              padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
                              decoration: BoxDecoration(
                                color: AppColors.surface,
                                borderRadius: BorderRadius.circular(20),
                                boxShadow: AppColors.cardShadow,
                              ),
                              child: Row(children: [
                                Container(
                                  width: 34,
                                  height: 34,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: AppColors.primary.withValues(alpha: 0.10),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    s.firstName.trim().isEmpty ? '?' : s.firstName.trim().substring(0, 1),
                                    style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w800, fontSize: 15),
                                  ),
                                ),
                                const SizedBox(width: 11),
                                Expanded(
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Text(s.fullName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5)),
                                    const SizedBox(height: 3),
                                    Text(
                                      [
                                        s.regNo,
                                        if (s.group.isNotEmpty) s.group,
                                        if (s.year.isNotEmpty) s.year,
                                      ].join(' · '),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: numStyle(size: 12, color: AppColors.muted),
                                    ),
                                  ]),
                                ),
                                IconButton(
                                  tooltip: 'حذف الطالب',
                                  icon: Icon(Icons.delete_outline, size: 21, color: AppColors.bad),
                                  onPressed: () => _confirmDelete(context, app, s),
                                ),
                              ]),
                            ),
                          );
                        },
                      ),
              ),
            ]),
    );
  }
}


/// The heading a group's students sit under in a list that carries more than
/// one group: the group's name, how many students, and nothing else.
class GroupHeading extends StatelessWidget {
  final GroupBucket bucket;
  const GroupHeading({required this.bucket});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 2),
      child: Row(children: [
        Container(
          width: 3,
          height: 15,
          decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(2)),
        ),
        const SizedBox(width: 8),
        Text(bucket.label, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
        const SizedBox(width: 6),
        Text('${bucket.count}', style: numStyle(size: 12.5, color: AppColors.muted, weight: FontWeight.w700)),
      ]),
    );
  }
}

/// The summary card that opens the whole roster, so the group cards never hide
/// the module's total.
class _AllCard extends StatelessWidget {
  final int total;
  final VoidCallback onTap;
  const _AllCard({required this.total, required this.onTap});

  @override
  Widget build(BuildContext context) => Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(20),
              boxShadow: AppColors.cardShadow,
            ),
            child: Row(children: [
              Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(Icons.groups_2_outlined, size: 19, color: AppColors.primary),
              ),
              const SizedBox(width: 11),
              const Expanded(
                child: Text('كل الطلبة', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
              ),
              Text('$total', style: numStyle(size: 24, weight: FontWeight.w800)),
              const SizedBox(width: 6),
              Icon(Icons.chevron_left, size: 20, color: AppColors.muted),
            ]),
          ),
        ),
      );
}

/// One card per group: the group name and how many students it holds.
class _GroupCard extends StatelessWidget {
  final GroupBucket bucket;
  final VoidCallback onTap;
  const _GroupCard({required this.bucket, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final empty = bucket.key.isEmpty;
    final tone = empty ? AppColors.warn : AppColors.primary;
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: empty ? AppColors.warn.withValues(alpha: 0.45) : AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(children: [
                Container(
                  width: 30,
                  height: 30,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: tone.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(9)),
                  child: Icon(empty ? Icons.help_outline : Icons.folder_shared_outlined, size: 17, color: tone),
                ),
                const Spacer(),
                Text('${bucket.count}', style: numStyle(size: 20, weight: FontWeight.w800, color: tone)),
              ]),
              Text(
                bucket.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
              ),
              Text('طالباً', style: TextStyle(fontSize: 11.5, color: AppColors.muted)),
            ],
          ),
        ),
      ),
    );
  }
}
