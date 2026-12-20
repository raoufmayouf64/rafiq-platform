import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../exams.dart';
import '../minutes.dart';
import '../theme.dart';
import '../widgets.dart';

/// The exams of this module: the teacher sets the date, the time and the room,
/// and nothing waits for anyone's approval. The same screen opens read-only
/// for the manager, who sees every exam and changes none.
class ExamsScreen extends StatefulWidget {
  const ExamsScreen({super.key, this.readOnly = false});

  final bool readOnly;

  @override
  State<ExamsScreen> createState() => _ExamsScreenState();
}

class _ExamsScreenState extends State<ExamsScreen> {
  final _api = examsApi();
  List<Exam> _list = const [];
  bool _loading = true;
  String? _error;

  String get _code {
    try {
      return context.read<AppState>().course.portalCode;
    } catch (_) {
      return '';
    }
  }

  List<String> get _groups {
    try {
      return Minutes.groupsOf(context.read<AppState>().snap);
    } catch (_) {
      return const [];
    }
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = widget.readOnly ? await _api.all() : await _api.list(_code);
      list.sort((a, b) => a.at.compareTo(b.at));
      if (!mounted) return;
      setState(() {
        _list = list;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'تعذر تحميل الامتحانات. تحقق من الاتصال ثم أعد المحاولة.';
        _loading = false;
      });
    }
  }

  Future<void> _edit([Exam? current]) async {
    final saved = await showModalBottomSheet<Exam>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _ExamSheet(exam: current, groups: _groups),
    );
    if (saved == null || !mounted) return;
    try {
      await _api.save(_code, saved);
      await _load();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('لم يُحفظ الامتحان. تحقق من الاتصال ثم أعد المحاولة.')),
      );
    }
  }

  Future<void> _delete(Exam e) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('حذف الامتحان'),
        content: Text('يُحذف امتحان ${e.dateText} على ${e.timeText}؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('إلغاء')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.bad),
            onPressed: () => Navigator.pop(d, true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _api.remove(e);
      await _load();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('لم يُحذف الامتحان. تحقق من الاتصال ثم أعد المحاولة.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final upcoming = _list.where((e) => e.endsAt.isAfter(now)).toList();
    final past = _list.where((e) => !e.endsAt.isAfter(now)).toList();
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.readOnly ? 'الامتحانات' : 'برمجة الامتحانات'),
        actions: [
          IconButton(tooltip: 'تحديث', icon: const Icon(Icons.refresh), onPressed: _load),
        ],
      ),
      floatingActionButton: widget.readOnly
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _edit(),
              icon: const Icon(Icons.event_available_outlined),
              label: const Text('امتحان جديد'),
            ),
      body: _loading
          ? const LoadingList()
          : _error != null
              ? EmptyState(icon: Icons.wifi_off_outlined, text: _error!)
              : _list.isEmpty
                  ? EmptyState(
                      icon: Icons.event_busy_outlined,
                      text: widget.readOnly
                          ? 'لا توجد امتحانات مبرمجة.'
                          : 'لا توجد امتحانات بعد. اضغط «امتحان جديد» وحدّد التاريخ والوقت والقاعة.',
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                      children: [
                        if (upcoming.isNotEmpty) ...[
                          const _Heading('قادمة'),
                          for (final e in upcoming) _tile(e, past: false),
                        ],
                        if (past.isNotEmpty) ...[
                          const _Heading('انتهت'),
                          for (final e in past.reversed) _tile(e, past: true),
                        ],
                      ],
                    ),
    );
  }

  Widget _tile(Exam e, {required bool past}) {
    final days = e.at.difference(DateTime.now()).inDays;
    final when = past
        ? 'انتهى'
        : days <= 0
            ? 'اليوم أو غداً'
            : days == 1
                ? 'بعد يوم'
                : days == 2
                    ? 'بعد يومين'
                    : 'بعد $days أيام';
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        leading: Container(
          width: 54,
          padding: const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(
            color: (past ? AppColors.muted : AppColors.primary).withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('${e.date.day}', style: numStyle(size: 18, weight: FontWeight.w800)),
            Text(monthName(e.date.month), style: TextStyle(fontSize: 10, color: AppColors.muted)),
          ]),
        ),
        title: Text(
          // The room is shown as he typed it: he may write «قاعة 7» or
          // «مدرج ب», and the card adds no word of its own.
          [e.group.isEmpty ? 'كل الأفواج' : e.group, if (e.room.isNotEmpty) e.room].join(' · '),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          [
            '${e.timeText} · ${e.minutes} د',
            if (widget.readOnly && e.moduleName.isNotEmpty) e.moduleName,
            if (e.note.isNotEmpty) e.note,
            when,
          ].join(' — '),
          style: TextStyle(color: AppColors.muted, fontSize: 12.5),
        ),
        trailing: widget.readOnly
            ? null
            : PopupMenuButton<String>(
                onSelected: (v) {
                  if (v == 'edit') _edit(e);
                  if (v == 'delete') _delete(e);
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'edit', child: Text('تعديل')),
                  PopupMenuItem(value: 'delete', child: Text('حذف')),
                ],
              ),
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 6, 4, 8),
        child: Text(text, style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.muted, fontSize: 13)),
      );
}

String monthName(int m) => const [
      'جانفي', 'فيفري', 'مارس', 'أفريل', 'ماي', 'جوان',
      'جويلية', 'أوت', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
    ][m - 1];

/// The one sheet that sets an exam: date, time, length, room, group, note.
class _ExamSheet extends StatefulWidget {
  const _ExamSheet({this.exam, required this.groups});
  final Exam? exam;
  final List<String> groups;

  @override
  State<_ExamSheet> createState() => _ExamSheetState();
}

class _ExamSheetState extends State<_ExamSheet> {
  late DateTime _date = widget.exam?.date ?? DateTime.now().add(const Duration(days: 7));
  late TimeOfDay _time = widget.exam == null
      ? const TimeOfDay(hour: 9, minute: 0)
      : TimeOfDay(hour: widget.exam!.at.hour, minute: widget.exam!.at.minute);
  late int _minutes = widget.exam?.minutes ?? 90;
  late String _group = widget.exam?.group ?? '';
  late final _room = TextEditingController(text: widget.exam?.room ?? '');
  late final _note = TextEditingController(text: widget.exam?.note ?? '');

  @override
  void dispose() {
    _room.dispose();
    _note.dispose();
    super.dispose();
  }

  String get _start => '${_time.hour.toString().padLeft(2, '0')}:${_time.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(widget.exam == null ? 'امتحان جديد' : 'تعديل الامتحان',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final d = await showDatePicker(
                      context: context,
                      initialDate: _date,
                      firstDate: DateTime.now().subtract(const Duration(days: 365)),
                      lastDate: DateTime.now().add(const Duration(days: 365 * 2)),
                      locale: const Locale('ar'),
                    );
                    if (d != null) setState(() => _date = d);
                  },
                  icon: const Icon(Icons.event_outlined),
                  label: Text('${_date.day}/${_date.month}/${_date.year}'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final t = await showTimePicker(context: context, initialTime: _time);
                    if (t != null) setState(() => _time = t);
                  },
                  icon: const Icon(Icons.schedule_outlined),
                  label: Text(_start),
                ),
              ),
            ]),
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              initialValue: _minutes,
              decoration: const InputDecoration(labelText: 'المدة'),
              items: const [
                DropdownMenuItem(value: 60, child: Text('ساعة')),
                DropdownMenuItem(value: 90, child: Text('ساعة ونصف')),
                DropdownMenuItem(value: 120, child: Text('ساعتان')),
                DropdownMenuItem(value: 180, child: Text('ثلاث ساعات')),
              ],
              onChanged: (v) => setState(() => _minutes = v ?? 90),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _group,
              decoration: const InputDecoration(labelText: 'الفوج'),
              items: [
                const DropdownMenuItem(value: '', child: Text('كل الأفواج')),
                for (final g in widget.groups) DropdownMenuItem(value: g, child: Text(g)),
              ],
              onChanged: (v) => setState(() => _group = v ?? ''),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _room,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(labelText: 'القاعة'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _note,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'ملاحظة (اختياري)'),
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: () => Navigator.pop(
                context,
                Exam(
                  id: widget.exam?.id ?? '',
                  group: _group,
                  date: _date,
                  start: _start,
                  minutes: _minutes,
                  room: _room.text.trim(),
                  note: _note.text.trim(),
                ),
              ),
              child: const Text('حفظ'),
            ),
          ]),
        ),
      ),
    );
  }
}
