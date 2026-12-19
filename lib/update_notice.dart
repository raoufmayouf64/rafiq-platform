import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'theme.dart';
import 'update_check.dart';

/// Whether the notice should be shown for a published build.
///
/// Shown once per new build: a build he has already dismissed stays dismissed
/// across launches, and the next build is offered again. Never shown when the
/// published build is not newer than the installed one.
bool shouldShowUpdate({required int latest, required int installed, int? dismissed}) {
  if (latest <= installed) return false;
  return dismissed == null || dismissed < latest;
}

/// The slim notice that says a newer build exists, with a button that opens
/// the download and a way to put it away.
///
/// It never blocks the app: it sits above the content, it can be dismissed,
/// and the dismissal is remembered for that build only. A failed check shows
/// nothing at all.
class UpdateNotice extends StatefulWidget {
  final Widget child;
  const UpdateNotice({super.key, required this.child});

  @override
  State<UpdateNotice> createState() => _UpdateNoticeState();
}

class _UpdateNoticeState extends State<UpdateNotice> {
  UpdateInfo? _info;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  Future<void> _check() async {
    final r = await checkUpdate();
    if (!mounted || r.state != UpdateState.newer || r.info == null) return;
    int? dismissed;
    try {
      final p = await SharedPreferences.getInstance();
      dismissed = p.getInt('update_dismissed_build');
    } catch (_) {}
    if (!mounted) return;
    if (!shouldShowUpdate(latest: r.info!.build, installed: kBuildNumber, dismissed: dismissed)) return;
    setState(() => _info = r.info);
  }

  Future<void> _dismiss() async {
    final b = _info?.build;
    setState(() => _info = null);
    if (b == null) return;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setInt('update_dismissed_build', b);
    } catch (_) {}
  }

  Future<void> _download() async {
    final u = _info?.url ?? '';
    if (u.isEmpty || _busy) return;
    setState(() => _busy = true);
    try {
      final uri = Uri.parse(u);
      // A link straight at the apk is opened the same way a page is: the
      // browser or the file host does the download, the app just hands over.
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          const SnackBar(content: Text('تعذّر فتح رابط التنزيل. جرّب من المتصفح.')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final info = _info;
    return Column(children: [
      if (info != null)
        Container(
          margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.primary.withValues(alpha: 0.25)),
          ),
          child: Row(children: [
            Icon(Icons.system_update_alt, size: 20, color: AppColors.primary),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('نسخة جديدة ${info.build} متوفرة',
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                if (info.notes.trim().isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(info.notes.trim(),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11.5, color: AppColors.muted)),
                  ),
              ]),
            ),
            TextButton(
              onPressed: _busy ? null : _download,
              child: Text(_busy ? '...' : 'تنزيل', style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
            IconButton(
              onPressed: _dismiss,
              tooltip: 'إغلاق',
              icon: const Icon(Icons.close, size: 18),
            ),
          ]),
        ),
      Expanded(child: widget.child),
    ]);
  }
}
