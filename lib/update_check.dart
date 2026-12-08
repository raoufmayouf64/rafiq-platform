import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'widgets.dart';

/// Build number of this app. Keep in step with pubspec.yaml (+N).
const int kBuildNumber = 2;
const String kVersionName = '1.1.0';

class UpdateInfo {
  final int build;
  final String version;
  final String url;
  final String notes;
  const UpdateInfo(this.build, this.version, this.url, this.notes);

  static UpdateInfo? fromMap(Map<String, dynamic>? m) {
    if (m == null) return null;
    final b = m['build'];
    final url = (m['url'] ?? '').toString();
    if (b is! num || url.isEmpty) return null;
    return UpdateInfo(b.toInt(), (m['version'] ?? '').toString(), url, (m['notes'] ?? '').toString());
  }

  bool get isNewer => build > kBuildNumber;
}

/// Reads the published latest-build record. Replaceable in tests.
Future<Map<String, dynamic>?> Function() updateFetcher = () async {
  final d = await FirebaseFirestore.instance.collection('app').doc('latest').get();
  return d.data();
};

/// Returns the newer build, or null when up to date or the check failed.
Future<UpdateInfo?> checkForUpdate() async {
  try {
    final u = UpdateInfo.fromMap(await updateFetcher());
    return (u != null && u.isNewer) ? u : null;
  } catch (_) {
    return null;
  }
}

Future<void> showUpdateDialog(BuildContext context, UpdateInfo u) async {
  final go = await confirmDialog(
    context,
    'يوجد إصدار جديد ${u.version}${u.notes.isEmpty ? '' : '\n${u.notes}'}\nتنزيل التحديث الآن؟',
    ok: 'تنزيل',
  );
  if (go) {
    final uri = Uri.tryParse(u.url);
    if (uri != null) await launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}
