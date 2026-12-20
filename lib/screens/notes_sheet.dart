import 'package:material_ui/material_ui.dart';

import '../models.dart';
import '../student_notes.dart';
import '../theme.dart';
import '../widgets.dart';

/// The notes on one student in this module: the teacher reads what he wrote
/// before, adds a sentence, and can take one back. The student reads the same
/// lines on his own screen.
class NotesSheet extends StatefulWidget {
  const NotesSheet({super.key, required this.student, required this.portalCode, this.kind = 'mark', this.sessionId = ''});

  final Student student;
  final String portalCode;
  final String kind;
  final String sessionId;

  @override
  State<NotesSheet> createState() => _NotesSheetState();
}

class _NotesSheetState extends State<NotesSheet> {
  final _api = notesApi();
  final _text = TextEditingController();
  List<StudentNote> _list = const [];
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final l = await _api.forStudent(widget.portalCode, widget.student.id);
      if (!mounted) return;
      setState(() {
        _list = l;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<void> _add() async {
    final body = _text.text.trim();
    if (body.isEmpty || _busy) return;
    setState(() => _busy = true);
    try {
      await _api.add(widget.portalCode, widget.student.id, body, kind: widget.kind, sessionId: widget.sessionId);
      _text.clear();
      await _load();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('لم تُحفظ الملاحظة. تحقق من الاتصال ثم أعد المحاولة.')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remove(StudentNote n) async {
    try {
      await _api.remove(n);
      await _load();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('لم تُحذف الملاحظة. تحقق من الاتصال ثم أعد المحاولة.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(
              widget.kind == 'absence'
                  ? 'ملاحظة على غياب ${widget.student.fullName}'
                  : 'ملاحظة على علامة ${widget.student.fullName}',
              style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            if (_loading)
              const Padding(padding: EdgeInsets.symmetric(vertical: 10), child: LinearProgressIndicator(minHeight: 2))
            else if (_list.isEmpty)
              Text('لا توجد ملاحظات بعد.', style: TextStyle(color: AppColors.muted, fontSize: 12.5))
            else
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 220),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: _list.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (c, i) {
                    final n = _list[i];
                    return Container(
                      padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
                      decoration: BoxDecoration(
                        color: AppColors.soft,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Icon(n.isAbsence ? Icons.event_busy_outlined : Icons.sticky_note_2_outlined,
                            size: 16, color: AppColors.primary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(n.body, style: const TextStyle(fontSize: 13, height: 1.35)),
                            if (n.at != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 3),
                                child: Text(
                                  '${n.at!.day}/${n.at!.month}/${n.at!.year}',
                                  style: TextStyle(fontSize: 10.5, color: AppColors.muted),
                                ),
                              ),
                          ]),
                        ),
                        IconButton(
                          tooltip: 'حذف',
                          icon: const Icon(Icons.close, size: 16),
                          onPressed: () => _remove(n),
                        ),
                      ]),
                    );
                  },
                ),
              ),
            const SizedBox(height: 12),
            TextField(
              controller: _text,
              maxLines: 2,
              maxLength: 200,
              decoration: InputDecoration(
                labelText: widget.kind == 'absence' ? 'ملاحظة على هذا الغياب' : 'ملاحظة على العلامة',
                hintText: 'سطر واحد يقرأه الطالب',
              ),
            ),
            const SizedBox(height: 4),
            FilledButton(
              onPressed: _busy ? null : _add,
              child: Text(_busy ? '…' : 'إضافة'),
            ),
          ]),
        ),
      ),
    );
  }
}

/// The student's own notes, across the modules he is in: read only, newest
/// first, with the module named so a note is never read against the wrong one.
class MyNotesScreen extends StatefulWidget {
  const MyNotesScreen({super.key});

  @override
  State<MyNotesScreen> createState() => _MyNotesScreenState();
}

class _MyNotesScreenState extends State<MyNotesScreen> {
  final _api = notesApi();
  List<StudentNote> _list = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final l = await _api.mine();
      if (!mounted) return;
      setState(() {
        _list = l;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('ملاحظات الأستاذ')),
      body: _loading
          ? const LoadingList()
          : _list.isEmpty
              ? const EmptyState(icon: Icons.sticky_note_2_outlined, text: 'لا توجد ملاحظات عليك.')
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                  itemCount: _list.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (c, i) {
                    final n = _list[i];
                    return Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(18),
                        boxShadow: AppColors.cardShadow,
                      ),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Icon(n.isAbsence ? Icons.event_busy_outlined : Icons.sticky_note_2_outlined,
                              size: 16, color: AppColors.primary),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              n.moduleName.isEmpty ? 'ملاحظة' : n.moduleName,
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                            ),
                          ),
                          if (n.at != null)
                            Text('${n.at!.day}/${n.at!.month}/${n.at!.year}',
                                style: TextStyle(fontSize: 11, color: AppColors.muted)),
                        ]),
                        const SizedBox(height: 8),
                        Text(n.body, style: const TextStyle(fontSize: 13.5, height: 1.4)),
                      ]),
                    );
                  },
                ),
    );
  }
}
