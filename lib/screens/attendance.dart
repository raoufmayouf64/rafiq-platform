import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../calc.dart';
import '../excel_io.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

const double _rowH = 46;
const double _cellW = 52;
const double _nameW = 132;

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

class AttendanceScreen extends StatelessWidget {
  const AttendanceScreen({super.key});

  Future<void> _addSession(BuildContext context, AppState app) async {
    final d = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (d != null) await app.addSession(d);
  }

  Future<void> _sessionMenu(BuildContext context, AppState app, Session s) async {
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
            leading: const Icon(Icons.delete_outline, color: AppColors.bad),
            title: const Text('حذف الحصة', style: TextStyle(color: AppColors.bad)),
            onTap: () => Navigator.pop(c, 'del'),
          ),
        ]),
      ),
    );
    if (choice == 'all') {
      await app.store.setAllPresent(s.id, app.students.map((e) => e.id).toList());
    } else if (choice == 'del' && context.mounted) {
      if (await confirmDialog(context, 'حذف الحصة ${s.number} وسجل حضورها؟', ok: 'حذف', danger: true)) {
        await app.store.deleteSession(s.id);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final s = app.snap;
    return Scaffold(
      appBar: AppBar(
        title: const Text('سجل الحضور'),
        actions: [
          IconButton(
            tooltip: 'تصدير Excel',
            icon: const Icon(Icons.download_outlined),
            onPressed: () => shareBytes(attendanceXlsx(s), 'attendance.xlsx'),
          ),
          IconButton(
            tooltip: 'إضافة حصة',
            icon: const Icon(Icons.add),
            onPressed: () => _addSession(context, app),
          ),
        ],
      ),
      body: app.loading
          ? const LoadingList()
          : s.students.isEmpty
              ? const EmptyState(icon: Icons.fact_check_outlined, text: 'أضف الطلبة أولاً من تبويب «الطلبة».')
              : s.sessions.isEmpty
                  ? EmptyState(
                      icon: Icons.event_outlined,
                      text: 'لا توجد حصص بعد.',
                      action: 'إضافة حصة',
                      onAction: () => _addSession(context, app),
                    )
                  : Column(children: [
                      const _Legend(),
                      Expanded(child: _Grid(app: app, onSession: (x) => _sessionMenu(context, app, x))),
                    ]),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend();
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
        child: Wrap(spacing: 12, runSpacing: 4, children: [
          for (final st in AttStatus.values)
            Row(mainAxisSize: MainAxisSize.min, children: [
              Container(
                width: 22,
                height: 22,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: _bg(st), borderRadius: BorderRadius.circular(6)),
                child: Text(st.short, style: TextStyle(color: _fg(st), fontWeight: FontWeight.w700, fontSize: 12)),
              ),
              const SizedBox(width: 4),
              Text(st.label, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
            ]),
        ]),
      );
}

class _Grid extends StatelessWidget {
  final AppState app;
  final void Function(Session) onSession;
  const _Grid({required this.app, required this.onSession});

  @override
  Widget build(BuildContext context) {
    final s = app.snap;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(0, 6, 0, 24),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // Pinned name column.
        SizedBox(
          width: _nameW,
          child: Column(children: [
            Container(height: _rowH, alignment: AlignmentDirectional.centerStart,
                padding: const EdgeInsetsDirectional.only(start: 14),
                child: const Text('الطالب', style: TextStyle(fontSize: 12, color: AppColors.muted))),
            for (final st in s.students)
              Container(
                height: _rowH,
                alignment: AlignmentDirectional.centerStart,
                padding: const EdgeInsetsDirectional.only(start: 14, end: 4),
                decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.border))),
                child: Text(st.fullName, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13)),
              ),
          ]),
        ),
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Column(children: [
              Row(children: [
                for (final x in s.sessions)
                  InkWell(
                    onTap: () => onSession(x),
                    child: SizedBox(
                      width: _cellW,
                      height: _rowH,
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Text('ح${x.number}', style: numStyle(size: 13, weight: FontWeight.w700)),
                        Text(x.date.length >= 10 ? x.date.substring(5) : x.date,
                            style: numStyle(size: 10, color: AppColors.muted)),
                      ]),
                    ),
                  ),
                SizedBox(
                  width: 64,
                  height: _rowH,
                  child: const Center(child: Text('/2', style: TextStyle(fontSize: 12, color: AppColors.muted))),
                ),
              ]),
              for (final st in s.students)
                Container(
                  decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.border))),
                  child: Row(children: [
                    for (final x in s.sessions)
                      _Cell(
                        status: Calc.statusOf(s, st.id, x.id),
                        onTap: () => app.cycleAttendance(st.id, x.id),
                      ),
                    SizedBox(
                      width: 64,
                      height: _rowH,
                      child: Center(
                        child: Text(Calc.fmt(Calc.attendancePoints(s, st.id)),
                            style: numStyle(size: 13, weight: FontWeight.w700)),
                      ),
                    ),
                  ]),
                ),
            ]),
          ),
        ),
      ]),
    );
  }
}

class _Cell extends StatelessWidget {
  final AttStatus status;
  final VoidCallback onTap;
  const _Cell({required this.status, required this.onTap});

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: SizedBox(
          width: _cellW,
          height: _rowH,
          child: Center(
            child: Semantics(
              label: status.label,
              child: Container(
                width: 36,
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: _bg(status), borderRadius: BorderRadius.circular(8)),
                child: Text(status.short,
                    style: TextStyle(color: _fg(status), fontWeight: FontWeight.w700, fontSize: 14)),
              ),
            ),
          ),
        ),
      );
}
