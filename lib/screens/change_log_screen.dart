import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../change_log.dart';
import '../failure_text.dart';
import '../theme.dart';
import '../widgets.dart';

/// The module's own history, newest first. The teacher reads his own module;
/// the manager opens the same list for every module and sees which one a line
/// belongs to.
class ChangeLogScreen extends StatefulWidget {
  const ChangeLogScreen({super.key, this.readOnly = false});

  final bool readOnly;

  @override
  State<ChangeLogScreen> createState() => _ChangeLogScreenState();
}

class _ChangeLogScreenState extends State<ChangeLogScreen> {
  final _api = changeLogApi();
  List<ChangeEntry> _list = const [];
  bool _loading = true;
  String? _error;

  String get _code {
    try {
      return context.read<AppState>().course.portalCode;
    } catch (_) {
      return '';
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
      final l = widget.readOnly ? await _api.all() : await _api.forModule(_code);
      if (!mounted) return;
      setState(() {
        _list = l;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = failureText(e, what: 'تعذر تحميل السجل');
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.readOnly ? 'سجل التغييرات' : 'سجل التغييرات'),
        actions: [IconButton(tooltip: 'تحديث', icon: const Icon(Icons.refresh), onPressed: _load)],
      ),
      body: _loading
          ? const LoadingList()
          : _error != null
              ? EmptyState(icon: Icons.wifi_off_outlined, text: _error!)
              : _list.isEmpty
                  ? const EmptyState(
                      icon: Icons.history,
                      text: 'لا يوجد سجل بعد. كل تغيير في العلامات أو الحضور أو الطلبة أو الامتحانات يُكتب هنا وحده.',
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                      itemCount: _list.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (c, i) {
                        final e = _list[i];
                        final when = e.at == null
                            ? ''
                            : '${e.at!.day}/${e.at!.month}/${e.at!.year} · ${e.at!.hour.toString().padLeft(2, '0')}:${e.at!.minute.toString().padLeft(2, '0')}';
                        return Container(
                          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: AppColors.cardShadow,
                          ),
                          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Container(
                              width: 30,
                              height: 30,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: _tint(e.action).withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(9),
                              ),
                              child: Icon(_icon(e), size: 16, color: _tint(e.action)),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(e.summary, style: const TextStyle(fontSize: 13, height: 1.35)),
                                const SizedBox(height: 3),
                                Text(
                                  [
                                    if (when.isNotEmpty) when,
                                    if (widget.readOnly && e.moduleName.isNotEmpty) e.moduleName,
                                  ].join(' — '),
                                  style: TextStyle(fontSize: 10.5, color: AppColors.muted),
                                ),
                              ]),
                            ),
                          ]),
                        );
                      },
                    ),
    );
  }

  IconData _icon(ChangeEntry e) => switch (e.table) {
        'grades' => Icons.grade_outlined,
        'attendance' => Icons.fact_check_outlined,
        'students' => Icons.person_outline,
        'exams' => Icons.event_note_outlined,
        _ => Icons.history,
      };

  Color _tint(String action) => switch (action) {
        'delete' => AppColors.bad,
        'insert' => AppColors.good,
        _ => AppColors.primary,
      };
}
