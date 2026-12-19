import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'design_system.dart';
import 'update_check.dart';

/// Whether the notice should be shown for a published build.
///
/// Shown once per new build: a build he has already put off stays put off
/// across launches, and the next build is offered again. Never shown when the
/// published build is not newer than the installed one.
bool shouldShowUpdate({required int latest, required int installed, int? dismissed}) {
  if (latest <= installed) return false;
  return dismissed == null || dismissed < latest;
}

/// The message that says a newer build exists.
///
/// It is a dialog, styled like the rest of the app, with «تحديث الآن» and
/// «لاحقًا». «لاحقًا» remembers that build, so it is not asked again, and the
/// app carries on underneath either way. A failed check shows nothing.
class UpdateNotice extends StatefulWidget {
  final Widget child;
  const UpdateNotice({super.key, required this.child});

  @override
  State<UpdateNotice> createState() => _UpdateNoticeState();
}

class _UpdateNoticeState extends State<UpdateNotice> {
  bool _asked = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  Future<void> _check() async {
    if (_asked) return;
    _asked = true;
    final r = await checkUpdate();
    if (!mounted || r.state != UpdateState.newer || r.info == null) return;
    final info = r.info!;
    int? dismissed;
    try {
      final p = await SharedPreferences.getInstance();
      dismissed = p.getInt('update_dismissed_build');
    } catch (_) {}
    if (!mounted) return;
    if (!shouldShowUpdate(latest: info.build, installed: kBuildNumber, dismissed: dismissed)) return;
    await _remember(info.build);
    if (!mounted) return;
    final go = await DsDialog.show(
      context,
      icon: Icons.system_update_alt,
      title: 'تحديث جديد متوفر',
      body: 'النسخة ${info.build} متوفرة الآن، وتشمل تحسينات وإصلاحات.',
      confirm: 'تحديث الآن',
      cancel: 'لاحقًا',
    );
    if (go == true) await _open(info.url);
  }

  Future<void> _remember(int build) async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setInt('update_dismissed_build', build);
    } catch (_) {}
  }

  Future<void> _open(String url) async {
    if (url.isEmpty) return;
    try {
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(content: Text('تعذّر فتح رابط التنزيل. جرّب من المتصفح.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
