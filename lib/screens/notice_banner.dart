import 'package:material_ui/material_ui.dart';

import '../admin_store.dart';
import '../theme.dart';

/// The newest platform notice, shown as a banner on the home screens. Any
/// signed-in user reads it; an admin writes it. Nothing shows when there is
/// no notice or no connection.
class NoticeBanner extends StatefulWidget {
  final Future<Notice?> Function()? loader;
  const NoticeBanner({super.key, this.loader});

  @override
  State<NoticeBanner> createState() => _NoticeBannerState();
}

class _NoticeBannerState extends State<NoticeBanner> {
  Notice? notice;
  bool hidden = false;

  @override
  void initState() {
    super.initState();
    (widget.loader ?? latestNotice)().then((n) {
      if (mounted && n != null) setState(() => notice = n);
    }).catchError((_) {});
  }

  @override
  Widget build(BuildContext context) {
    final n = notice;
    if (n == null || hidden) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 10, 14, 2),
      padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.22)),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.campaign_outlined, size: 20, color: AppColors.primary),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (n.title.isNotEmpty)
              Text(n.title, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, height: 1.5)),
            Text(n.text, style: const TextStyle(fontSize: 13.5, height: 1.55)),
          ]),
        ),
        IconButton(
          visualDensity: VisualDensity.compact,
          tooltip: 'إخفاء',
          icon: const Icon(Icons.close, size: 18),
          onPressed: () => setState(() => hidden = true),
        ),
      ]),
    );
  }
}
