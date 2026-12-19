import 'dart:async';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../calc.dart';
import '../excel_io.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'qr_screens.dart';
import 'students.dart' show GroupBucket, groupBuckets;

Color _bg(AttStatus s) => switch (s) {
      AttStatus.present => AppColors.good.withValues(alpha: 0.12),
      AttStatus.absent => AppColors.bad.withValues(alpha: 0.12),
      AttStatus.late => AppColors.warn.withValues(alpha: 0.14),
      AttStatus.excused => AppColors.primary.withValues(alpha: 0.12),
      AttStatus.dropped => AppColors.muted.withValues(alpha: 0.18),
    };

Color _fg(AttStatus s) => switch (s) {
      AttStatus.present => AppColors.good,
      AttStatus.absent => AppColors.bad,
      AttStatus.late => AppColors.warn,
      AttStatus.excused => AppColors.primary,
      AttStatus.dropped => AppColors.muted,
    };

const _weekdays = ['الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];
const _months = [
  'جانفي', 'فيفري', 'مارس', 'أفريل', 'ماي', 'جوان',
  'جويلية', 'أوت', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
];

/// Session date pieces for display: weekday name, day number, month name.
({String weekday, String day, String month, String full})? _dateParts(String iso) {
  final d = DateTime.tryParse(iso);
  if (d == null) return null;
  final wd = _weekdays[d.weekday - 1];
  final m = _months[d.month - 1];
  return (weekday: wd, day: '${d.day}', month: m, full: '$wd ${d.day} $m ${d.year}');
}

class AttendanceScreen extends StatefulWidget {
  final Widget? drawer;
  const AttendanceScreen({super.key, this.drawer});

  @override
  State<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends State<AttendanceScreen> {
  /// The group whose class is on screen. Its sessions and its students are
  /// the only ones shown; null means the first group of the roster.
  String? _group;
  String? _sel;

  Future<void> _addSession(BuildContext context, AppState app, GroupBucket? bucket) async {
    final d = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (d == null) return;
    // The session belongs to the group it was held for, so its roster is
    // that group's students and never the whole module's.
    final g = bucket == null || bucket.key.isEmpty ? '' : bucket.label;
    await app.addSession(d, groups: g.isEmpty ? const [] : [g]);
  }

  Future<void> _sessionMenu(BuildContext context, AppState app, Session s, List<Student> students) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.surface,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            title: Text('حصة ${s.number} · ${s.date}', style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
          ListTile(
            leading: const Icon(Icons.done_all),
            title: const Text('تحديد الكل حاضر'),
            onTap: () => Navigator.pop(c, 'all'),
          ),
          ListTile(
            leading: Icon(Icons.delete_outline, color: AppColors.bad),
            title: Text('حذف الحصة', style: TextStyle(color: AppColors.bad)),
            onTap: () => Navigator.pop(c, 'del'),
          ),
        ]),
      ),
    );
    if (choice == 'all') {
      await app.store.setAllPresent(s.id, students.map((e) => e.id).toList());
    } else if (choice == 'del' && context.mounted) {
      if (await confirmDialog(context, 'حذف الحصة ${s.number} وسجل حضورها؟', ok: 'حذف', danger: true)) {
        await app.store.deleteSession(s.id);
      }
    }
  }

  Future<void> _import(BuildContext context, AppState app) async {
    // No type filter on purpose: some providers (chat apps, cloud roots) report
    // a .xlsx as a generic type, and Android then greys the file out so it can
    // never be tapped. Accept any file here and judge it by its bytes below.
    final f = await FilePicker.pickFile(type: FileType.any);
    if (f == null) return; // the teacher cancelled: nothing to say
    // On Android the picker hands back a content:// URI, and PlatformFile.path
    // is null for anything that is not a local file, so reading by path made
    // the whole import do nothing at all. readAsBytes() works for both.
    final Uint8List bytes;
    try {
      bytes = await f.readAsBytes();
    } catch (_) {
      if (context.mounted) toast(context, 'تعذر قراءة الملف المختار. جرّب ملف .xlsx آخر.');
      return;
    }
    // The bytes decide, not the name: a legacy .xls is an OLE2 container that
    // this parser cannot read, and saying so beats "not a valid Excel file".
    if (isLegacyXls(bytes)) {
      if (context.mounted) {
        toast(context, 'هذا ملف Excel قديم بصيغة .xls. افتحه في Excel أو LibreOffice واحفظه بصيغة .xlsx ثم أعد المحاولة.');
      }
      return;
    }
    if (!isZip(bytes)) {
      if (context.mounted) toast(context, 'الملف المختار ليس ملف Excel.');
      return;
    }
    final RegisterParse p;
    try {
      p = parseRegister(bytes, app.snap);
    } catch (_) {
      if (context.mounted) toast(context, 'تعذر قراءة الملف. إن كان محمياً بكلمة سر، احفظه بدون حماية بصيغة .xlsx.');
      return;
    }
    if (!context.mounted) return;
    if (p.cells.isEmpty) {
      toast(context, p.problems.isEmpty
          ? 'لم أجد بيانات حضور في الملف. الصيغة: رقم التسجيل ثم أعمدة «حصة 1»، «حصة 2»…'
          : p.problems.first);
      return;
    }
    final ok = await showDialog<bool>(context: context, builder: (_) => RegisterPreview(p: p));
    if (ok != true || !context.mounted) return;
    final cells = p.cells.where((c) => c.changed).toList();
    if (cells.isEmpty) {
      toast(context, 'لا جديد في الملف، السجل مطابق.');
      return;
    }
    toast(context, 'تم استيراد السجل: ${cells.length} تعديلاً');
    // Fire-and-report, like the student save: the grid updates locally at
    // once through the stream, and a server rejection is surfaced.
    unawaited(Future.wait([
      for (final c in cells) app.store.setAttendance(c.studentId, c.sessionId, c.status),
    ]).catchError((Object e) {
      if (context.mounted) toast(context, 'تعذر حفظ بعض التعديلات على الخادم ($e)');
      return <void>[];
    }));
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final s = app.view;
    final drawer = widget.drawer;
    final buckets = groupBuckets(s.students);
    GroupBucket? bucket;
    for (final b in buckets) {
      if (b.key == _group) bucket = b;
    }
    bucket ??= buckets.isEmpty ? null : buckets.first;
    final all = [...s.sessions]..sort((a, b) => a.number.compareTo(b.number));
    final sessions = bucket == null ? all : all.where((x) => x.inGroup(bucket!.key)).toList();
    Session? selected;
    for (final x in sessions) {
      if (x.id == _sel) selected = x;
    }
    selected ??= sessions.isEmpty ? null : sessions.last;
    final roster = bucket?.students ?? s.students;
    return Scaffold(
      drawer: drawer,
      appBar: AppBar(
        title: const Text('سجل الحضور'),
        actions: [
          IconButton(
            tooltip: 'استيراد Excel',
            icon: const Icon(Icons.upload_file_outlined),
            onPressed: () => _import(context, app),
          ),
          IconButton(
            tooltip: 'تصدير Excel',
            icon: const Icon(Icons.download_outlined),
            onPressed: () => shareBytes(attendanceXlsx(s), 'attendance.xlsx'),
          ),
          IconButton(
            tooltip: 'إضافة حصة',
            icon: const Icon(Icons.add),
            onPressed: () => _addSession(context, app, bucket),
          ),
        ],
      ),
      body: app.loading
          ? const LoadingList()
          : s.students.isEmpty
              ? const EmptyState(icon: Icons.fact_check_outlined, text: 'أضف الطلبة أولاً من تبويب «الطلبة».')
              : Column(children: [
                  _GroupBar(
                    buckets: buckets,
                    selected: bucket?.key ?? '',
                    sessions: all,
                    onSelect: (k) => setState(() {
                      _group = k;
                      _sel = null;
                    }),
                  ),
                  if (selected == null)
                    Expanded(
                      child: EmptyState(
                        icon: Icons.event_outlined,
                        text: bucket == null
                            ? 'لا توجد حصص بعد.'
                            : 'لا توجد حصص لـ«${bucket.label}» بعد.',
                        action: 'إضافة حصة',
                        onAction: () => _addSession(context, app, bucket),
                      ),
                    )
                  else
                    Expanded(
                      child: Column(children: [
                        _DayStrip(
                          sessions: sessions,
                          selectedId: selected.id,
                          onSelect: (x) => setState(() => _sel = x.id),
                        ),
                        _SessionHeader(
                          session: selected,
                          app: app,
                          students: roster,
                          onMenu: () => _sessionMenu(context, app, selected!, roster),
                        ),
                        Expanded(child: _StudentList(app: app, session: selected, students: roster)),
                      ]),
                    ),
                ]),
    );
  }
}

/// Preview of a parsed register import: what matches, what changes, and
/// what was skipped, before anything is written.
class RegisterPreview extends StatelessWidget {
  final RegisterParse p;
  const RegisterPreview({super.key, required this.p});

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('استيراد سجل الحضور'),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('طلبة مطابقون: ${p.matchedStudents}'),
          Text('حصص مطابقة: ${p.matchedSessions}'),
          Text('خانات معبأة في الملف: ${p.filledCells}'),
          Text('تعديلات ستُطبق: ${p.changedCells}',
              style: const TextStyle(fontWeight: FontWeight.w700)),
          if (p.problems.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text('ملاحظات:', style: TextStyle(color: AppColors.muted, fontSize: 13)),
            const SizedBox(height: 4),
            for (final pr in p.problems.take(6))
              Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Text(pr, style: TextStyle(fontSize: 12, color: AppColors.warn)),
              ),
            if (p.problems.length > 6)
              Text('و ${p.problems.length - 6} ملاحظات أخرى',
                  style: TextStyle(fontSize: 12, color: AppColors.muted)),
          ],
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
        FilledButton(
          onPressed: p.changedCells == 0 ? null : () => Navigator.pop(context, true),
          child: const Text('تطبيق'),
        ),
      ],
    );
  }
}

/// The module's groups, one chip each, with how many students and sessions
/// each one carries. A session belongs to a group, so this is the first
/// choice on the screen, and everything under it is that group's alone.
class _GroupBar extends StatelessWidget {
  final List<GroupBucket> buckets;
  final String selected;
  final List<Session> sessions;
  final ValueChanged<String> onSelect;
  const _GroupBar({required this.buckets, required this.selected, required this.sessions, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 62,
      child: ListView.separated(
        key: const ValueKey('group-bar'),
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
        itemCount: buckets.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final b = buckets[i];
          final on = b.key == selected;
          final n = sessions.where((x) => x.inGroup(b.key)).length;
          return InkWell(
            key: ValueKey('grp-${b.key}'),
            borderRadius: BorderRadius.circular(999),
            onTap: () => onSelect(b.key),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: on ? AppColors.primary : AppColors.surface,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: on ? AppColors.primary : AppColors.border),
                boxShadow: on ? AppColors.actionShadow : null,
              ),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(b.label,
                    style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: on ? Colors.white : null)),
                const SizedBox(height: 2),
                Text('${b.count} طالباً · $n حصة',
                    style: TextStyle(fontSize: 11, color: on ? Colors.white70 : AppColors.muted)),
              ]),
            ),
          );
        },
      ),
    );
  }
}

/// Horizontal strip of session days: weekday, day number and month, with
/// the session number. The selected day is filled.
class _DayStrip extends StatefulWidget {
  final List<Session> sessions;
  final String selectedId;
  final ValueChanged<Session> onSelect;
  const _DayStrip({required this.sessions, required this.selectedId, required this.onSelect});

  @override
  State<_DayStrip> createState() => _DayStripState();
}

class _DayStripState extends State<_DayStrip> {
  final _selKey = GlobalKey();

  void _reveal() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final c = _selKey.currentContext;
      if (c != null && mounted) {
        Scrollable.ensureVisible(c, alignment: 0.5, duration: const Duration(milliseconds: 200));
      }
    });
  }

  @override
  void initState() {
    super.initState();
    _reveal();
  }

  @override
  void didUpdateWidget(covariant _DayStrip old) {
    super.didUpdateWidget(old);
    if (old.selectedId != widget.selectedId || old.sessions.length != widget.sessions.length) _reveal();
  }

  @override
  Widget build(BuildContext context) {
    final sessions = widget.sessions;
    final selectedId = widget.selectedId;
    final onSelect = widget.onSelect;
    return SizedBox(
      height: 92,
      child: ListView.separated(
        key: const ValueKey('day-strip'),
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        itemCount: sessions.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final x = sessions[i];
          final on = x.id == selectedId;
          final dp = _dateParts(x.date);
          return InkWell(
            key: ValueKey('day-${x.number}'),
            borderRadius: BorderRadius.circular(14),
            onTap: () => onSelect(x),
            child: Container(
              key: on ? _selKey : null,
              width: 70,
              decoration: BoxDecoration(
                color: on ? AppColors.primary : AppColors.surface,
                borderRadius: BorderRadius.circular(18),
                boxShadow: on ? AppColors.actionShadow : AppColors.cardShadow,
              ),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text(dp?.weekday ?? 'حصة', style: TextStyle(fontSize: 11, color: on ? Colors.white70 : AppColors.muted)),
                Text(dp?.day ?? '${x.number}',
                    style: numStyle(size: 22, weight: FontWeight.w800, color: on ? Colors.white : null)),
                Text(dp?.month ?? x.date, style: TextStyle(fontSize: 11, color: on ? Colors.white70 : AppColors.muted)),
              ]),
            ),
          );
        },
      ),
    );
  }
}

/// Title of the selected session with its counts and a menu.
class _SessionHeader extends StatelessWidget {
  final Session session;
  final AppState app;

  /// The session's group roster: its counts, «الكل حاضر» and the QR start
  /// all work on these students only.
  final List<Student> students;
  final VoidCallback onMenu;
  const _SessionHeader({required this.session, required this.app, required this.students, required this.onMenu});

  @override
  Widget build(BuildContext context) {
    final s = app.view;
    var p = 0, a = 0, e = 0;
    for (final st in students) {
      switch (Calc.statusOf(s, st.id, session.id)) {
        case AttStatus.absent:
          a++;
        case AttStatus.excused:
          e++;
        case AttStatus.present:
          p++;
        default:
      }
    }
    final dp = _dateParts(session.date);
    Widget chip(String t, int n, Color c) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(color: c.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
          child: Text('$n $t', style: TextStyle(color: c, fontWeight: FontWeight.w700, fontSize: 12.5)),
        );
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 2, 16, 12),
      padding: const EdgeInsets.fromLTRB(16, 16, 12, 16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(24),
        boxShadow: AppColors.cardShadow,
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
       Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('الحصة ${session.number}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            Text('${session.groupLabel} · ${dp?.full ?? session.date}',
                style: TextStyle(color: AppColors.muted, fontSize: 12.5)),
            const SizedBox(height: 6),
            Wrap(spacing: 6, children: [
              chip('حاضر', p, AppColors.good),
              chip('غائب', a, AppColors.bad),
              chip('مبرر', e, AppColors.primary),
            ]),
          ]),
        ),
        IconButton(key: const ValueKey('session-menu'), icon: const Icon(Icons.more_vert), onPressed: onMenu),
       ]),
       const SizedBox(height: 10),
       Padding(
        padding: const EdgeInsetsDirectional.only(end: 8),
        child: OutlinedButton.icon(
          key: const ValueKey('mark-all'),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.good,
            backgroundColor: AppColors.good.withValues(alpha: 0.10),
            side: BorderSide.none,
            shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(16))),
            minimumSize: const Size.fromHeight(46),
          ),
          icon: const Icon(Icons.done_all, size: 20),
          label: const Text('تحديد الكل حاضر', style: TextStyle(fontWeight: FontWeight.w800)),
          onPressed: () => app.store.setAllPresent(session.id, students.map((e) => e.id).toList()),
        ),
       ),
       const SizedBox(height: 8),
       Padding(
        padding: const EdgeInsetsDirectional.only(end: 8),
        child: FilledButton.icon(
          key: const ValueKey('qr-start'),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(42)),
          icon: const Icon(Icons.qr_code_2, size: 20),
          label: const Text('بدء الحصة بالرمز', style: TextStyle(fontWeight: FontWeight.w700)),
          onPressed: () async {
            final ok = await confirmDialog(context,
                'سيُحدَّد الطلبة غير المسجلين في هذه الحصة غائبين، ثم يتحول إلى حاضر كل من يمسح الرمز. تابع؟',
                ok: 'ابدأ');
            if (ok && context.mounted) pushApp(context, QrSessionScreen(session: session, students: students));
          },
        ),
       ),
      ]),
    );
  }
}

class _StudentList extends StatelessWidget {
  final AppState app;
  final Session session;
  final List<Student> students;
  const _StudentList({required this.app, required this.session, required this.students});

  Future<void> _pick(BuildContext context, Student st, AttStatus cur) async {
    final r = await showModalBottomSheet<AttStatus>(
      context: context,
      backgroundColor: AppColors.surface,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(st.fullName, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            Text('الحصة ${session.number}', style: TextStyle(color: AppColors.muted, fontSize: 12.5)),
            const SizedBox(height: 12),
            for (final o in const [AttStatus.present, AttStatus.absent, AttStatus.excused])
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: InkWell(
                  key: ValueKey('opt-${o.name}'),
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => Navigator.pop(c, o),
                  child: Container(
                    height: 50,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: _bg(o),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: o == cur ? _fg(o) : Colors.transparent, width: 1.6),
                    ),
                    child: Row(children: [
                      Icon(_icon(o), color: _fg(o)),
                      const SizedBox(width: 10),
                      Text(_name(o), style: TextStyle(color: _fg(o), fontWeight: FontWeight.w800, fontSize: 16)),
                      const Spacer(),
                      if (o == cur) Icon(Icons.check_circle, color: _fg(o)),
                    ]),
                  ),
                ),
              ),
          ]),
        ),
      ),
    );
    if (r != null && r != cur) await app.store.setAttendance(st.id, session.id, r);
  }

  @override
  Widget build(BuildContext context) {
    final s = app.view;
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
      itemCount: students.length,
      separatorBuilder: (_, _) => const SizedBox(height: 9),
      itemBuilder: (_, i) {
        final st = students[i];
        final cur = Calc.statusOf(s, st.id, session.id);
        final abs = Calc.count(s, st.id, AttStatus.absent);
        return Container(
          key: ValueKey('stu-${st.id}'),
          padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(18),
            boxShadow: AppColors.cardShadow,
          ),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(st.fullName, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600)),
                if (abs > 0) ...[
                  const SizedBox(height: 2),
                  Text('غيابات: $abs', style: TextStyle(fontSize: 11.5, color: AppColors.muted)),
                ],
              ]),
            ),
            InkWell(
              key: ValueKey('status-${st.id}'),
              borderRadius: BorderRadius.circular(11),
              onTap: () => _pick(context, st, cur),
              child: Container(
                width: 96,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: _bg(cur), borderRadius: BorderRadius.circular(11)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(_name(cur), style: TextStyle(color: _fg(cur), fontWeight: FontWeight.w800, fontSize: 13.5)),
                  Icon(Icons.expand_more, size: 18, color: _fg(cur)),
                ]),
              ),
            ),
          ]),
        );
      },
    );
  }
}

String _name(AttStatus s) => s.label;

IconData _icon(AttStatus s) => switch (s) {
      AttStatus.present => Icons.check_circle_outline,
      AttStatus.absent => Icons.cancel_outlined,
      AttStatus.excused => Icons.description_outlined,
      AttStatus.late => Icons.schedule,
      AttStatus.dropped => Icons.person_off_outlined,
    };
