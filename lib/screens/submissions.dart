import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_state.dart';
import '../models.dart';
import '../pdf_service.dart';
import '../theme.dart';
import '../widgets.dart';
import 'research_mgmt.dart' show softCard;

/// Teacher view (design F): two tabs, who submitted a research PDF and who has not.
class SubmissionsScreen extends StatefulWidget {
  /// Opens one student's file. Replaced in tests.
  final Future<void> Function(String code, String reg)? opener;
  const SubmissionsScreen({super.key, this.opener});

  @override
  State<SubmissionsScreen> createState() => _SubmissionsScreenState();
}

class _SubmissionsScreenState extends State<SubmissionsScreen> {
  bool done = true;
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    try {
      await context.read<AppState>().refreshSubmissions();
      error = null;
    } catch (_) {
      error = 'تعذر تحميل التسليمات';
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> _open(Student st) async {
    final code = context.read<AppState>().course.portalCode;
    try {
      if (widget.opener != null) {
        await widget.opener!(code, st.regNo);
      } else {
        final u = await PdfApi.instance.viewUrl(code, st.regNo);
        if (!await launchUrl(u, mode: LaunchMode.externalApplication)) throw StateError('no viewer');
      }
    } catch (_) {
      if (mounted) toast(context, 'تعذر فتح الملف');
    }
  }

  Widget _tab(String t, bool on, VoidCallback f, Key k) => Expanded(
        child: GestureDetector(
          key: k,
          onTap: f,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            padding: const EdgeInsets.symmetric(vertical: 11),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: on ? AppColors.primary : AppColors.surface,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: on ? AppColors.primary : AppColors.border),
              boxShadow: on ? AppColors.actionShadow : null,
            ),
            child: Text(t, style: TextStyle(color: on ? Colors.white : AppColors.muted, fontWeight: FontWeight.w800, fontSize: 13)),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final sts = [...app.students]..sort((a, b) => a.fullName.compareTo(b.fullName));
    final yes = [for (final s in sts) if (app.submissions[s.id] != null) s];
    final no = [for (final s in sts) if (app.submissions[s.id] == null) s];
    final list = done ? yes : no;
    return Scaffold(
      appBar: AppBar(title: const Text('تسليمات البحوث')),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: softCard(),
            child: Material(
              type: MaterialType.transparency,
              child: Column(children: [
              Row(children: [
                _tab('سلّموا (${yes.length})', done, () => setState(() => done = true), const ValueKey('tab-done')),
                const SizedBox(width: 8),
                _tab('لم يسلّموا (${no.length})', !done, () => setState(() => done = false), const ValueKey('tab-todo')),
              ]),
              const SizedBox(height: 8),
              if (loading)
                const Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator())
              else if (error != null)
                Padding(padding: const EdgeInsets.all(20), child: Text(error!, style: TextStyle(color: AppColors.bad)))
              else if (list.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(done ? 'لم يسلّم أحد بعد.' : 'الجميع سلّم بحثه.', style: TextStyle(color: AppColors.muted)),
                )
              else
                for (final s in list)
                  ListTile(
                    key: ValueKey('sub-${s.id}'),
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    onTap: done ? () => _open(s) : null,
                    leading: Icon(Icons.picture_as_pdf_outlined, color: done ? AppColors.bad : AppColors.muted),
                    title: Text(s.fullName, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                    subtitle: Text(
                        done ? '${app.submissions[s.id]!.sizeLabel} · ${app.submissions[s.id]!.dateLabel}' : s.group,
                        style: const TextStyle(fontSize: 11.5)),
                    trailing: done ? const Icon(Icons.chevron_left) : null,
                  ),
            ]),
            ),
          ),
        ]),
      ),
    );
  }
}
