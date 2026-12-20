import 'dart:async';
import 'dart:convert' show jsonDecode;
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:open_filex/open_filex.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:path_provider/path_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'data/sb.dart';

import 'theme.dart';

/// Build number of this app. Keep in step with pubspec.yaml (+N).
/// The build this binary is. It is written here, not read from the store, so
/// it has to be bumped with `pubspec.yaml` on every release: build 66 shipped
/// saying 65, and every launch offered an update to a build it already was.
const int kBuildNumber = 79;
const String kVersionName = '1.6.9';

class UpdateInfo {
  final int build;
  final String version;
  final String url;
  final String notes;

  /// What the published file must weigh and hash to. Empty or zero means the
  /// record did not say, and only the apk signature check applies.
  final String md5;
  final int size;
  const UpdateInfo(this.build, this.version, this.url, this.notes, {this.md5 = '', this.size = 0});

  static UpdateInfo? fromMap(Map<String, dynamic>? m) {
    if (m == null) return null;
    final b = m['build'];
    final url = (m['url'] ?? '').toString();
    if (b is! num || url.isEmpty) return null;
    final sz = m['size'];
    return UpdateInfo(
      b.toInt(),
      (m['version'] ?? '').toString(),
      url,
      (m['notes'] ?? '').toString(),
      md5: (m['md5'] ?? '').toString().trim().toLowerCase(),
      size: sz is num ? sz.toInt() : 0,
    );
  }

  bool get isNewer => build > kBuildNumber;
}

/// Reads the newest published build. Replaceable in tests.
///
/// The source of truth is his own repository: each build is published there as
/// a release asset, and that URL returns the apk itself, which is what the
/// in-app download needs. The small `app/latest` document stays as a fallback
/// for the case where the release cannot be read, so one broken route never
/// leaves him without a notice.
Future<Map<String, dynamic>?> Function() updateFetcher = _fetchPublished;

const String kRepo = 'raoufmayouf64/rafiq-platform';

Future<Map<String, dynamic>?> _fetchPublished() async {
  try {
    final res = await http.get(
      Uri.parse('https://api.github.com/repos/$kRepo/releases/latest'),
      headers: const {'Accept': 'application/vnd.github+json'},
    ).timeout(const Duration(seconds: 8));
    if (res.statusCode == 200) {
      final j = jsonDecode(res.body) as Map<String, dynamic>;
      final tag = (j['tag_name'] ?? '').toString();
      // Only our own per-build tags count (v1.6.9-57). An older hand-made
      // release such as v1.6.9 must never be read as a build number.
      final build = int.tryParse(RegExp(r'-(\d+)$').firstMatch(tag)?.group(1) ?? '');
      final assets = (j['assets'] as List?) ?? const [];
      for (final raw in assets) {
        final a = raw as Map<String, dynamic>;
        final name = (a['name'] ?? '').toString();
        if (!name.toLowerCase().endsWith('.apk')) continue;
        final url = (a['browser_download_url'] ?? '').toString();
        if (build == null || build == 0 || url.isEmpty) break;
        return {
          'build': build,
          'version': (j['name'] ?? '').toString(),
          'url': url,
          'notes': (j['name'] ?? '').toString(),
          'size': a['size'],
        };
      }
    }
  } catch (_) {
    // Fall through to the document.
  }
  try {
    if (kUseSupabase) {
      final r = await sb.from('app_release').select().eq('id', 1).maybeSingle();
      if (r == null) return null;
      return {
        'build': r['build'],
        'version': (r['version'] ?? '').toString(),
        'url': (r['url'] ?? '').toString(),
        'md5': (r['md5'] ?? '').toString(),
        'size': r['size'],
        'notes': (r['notes'] ?? '').toString(),
      };
    }
    final d = await FirebaseFirestore.instance.collection('app').doc('latest').get();
    return d.data();
  } catch (_) {
    return null;
  }
}

enum UpdateState { newer, upToDate, failed }

class UpdateResult {
  final UpdateState state;
  final UpdateInfo? info;
  const UpdateResult(this.state, [this.info]);
}

/// Checks the published record. A failed read is reported as [UpdateState.failed]
/// and never as "up to date".
Future<UpdateResult> checkUpdate() async {
  try {
    final m = await updateFetcher();
    if (m == null) return const UpdateResult(UpdateState.failed);
    final u = UpdateInfo.fromMap(m);
    if (u == null) return const UpdateResult(UpdateState.failed);
    return u.isNewer ? UpdateResult(UpdateState.newer, u) : const UpdateResult(UpdateState.upToDate);
  } catch (_) {
    return const UpdateResult(UpdateState.failed);
  }
}

/// Returns the newer build, or null when up to date or the check failed.
Future<UpdateInfo?> checkForUpdate() async => (await checkUpdate()).info;

/// True when the link points straight at an .apk file (a page such as a
/// file-host landing page cannot be downloaded by the app).
bool isDirectApk(String url) {
  final u = Uri.tryParse(url);
  return u != null && u.hasScheme && u.path.toLowerCase().endsWith('.apk');
}

/// Downloads the APK to the app cache and returns its path. [onProgress]
/// gets 0..1 (or -1 when the size is unknown). Replaceable in tests.
Future<String> Function(String url, void Function(double) onProgress, {String md5, int size}) apkDownloader =
    _downloadApk;

/// md5 of a file on disk, read in chunks so an 80 MB apk does not sit in memory.
Future<String> md5OfFile(String path) async {
  final sink = _DigestSink();
  final input = md5.startChunkedConversion(sink);
  await for (final chunk in File(path).openRead()) {
    input.add(chunk);
  }
  input.close();
  return sink.value.toString();
}

class _DigestSink implements Sink<Digest> {
  Digest? _last;
  @override
  void add(Digest data) => _last = data;
  @override
  void close() {}
  Digest get value => _last ?? Digest(const <int>[]);
}

Future<String> _downloadApk(String url, void Function(double) onProgress, {String md5 = '', int size = 0}) async {
  final dir = await getTemporaryDirectory();
  final file = File('${dir.path}/alrafiq-update.apk');
  if (file.existsSync()) file.deleteSync();
  final client = http.Client();
  try {
    final res = await client.send(http.Request('GET', Uri.parse(url)));
    if (res.statusCode != 200) throw HttpException('HTTP ${res.statusCode}');
    final total = res.contentLength ?? -1;
    var got = 0;
    final sink = file.openWrite();
    try {
      await for (final chunk in res.stream) {
        sink.add(chunk);
        got += chunk.length;
        onProgress(total > 0 ? got / total : -1);
      }
    } finally {
      await sink.close();
    }
    // An APK is a zip file: it starts with "PK". Anything else (an error page)
    // must never reach the installer.
    final head = await file.openRead(0, 2).first;
    if (head.length < 2 || head[0] != 0x50 || head[1] != 0x4B) {
      file.deleteSync();
      throw const FormatException('not an apk');
    }
    // The published record says what the file must weigh and hash to. A file
    // that does not match is thrown away, never handed to the installer.
    if (size > 0 && file.lengthSync() != size) {
      file.deleteSync();
      throw const FormatException('size mismatch');
    }
    if (md5.isNotEmpty && await md5OfFile(file.path) != md5.toLowerCase()) {
      file.deleteSync();
      throw const FormatException('md5 mismatch');
    }
    return file.path;
  } finally {
    client.close();
  }
}

/// Opens the system installer for a downloaded APK. Replaceable in tests.
Future<void> Function(String path) apkInstaller = (path) async {
  await OpenFilex.open(path, type: 'application/vnd.android.package-archive');
};

class _UpdateDialog extends StatefulWidget {
  final UpdateInfo info;
  const _UpdateDialog(this.info);
  @override
  State<_UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<_UpdateDialog> {
  bool busy = false;
  double progress = 0;
  String? error;

  Future<void> _go() async {
    final u = widget.info;
    if (!isDirectApk(u.url)) {
      // Not a direct file: open the link in the browser instead.
      final uri = Uri.tryParse(u.url);
      if (uri != null) await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (mounted) Navigator.pop(context);
      return;
    }
    setState(() {
      busy = true;
      error = null;
      progress = 0;
    });
    try {
      final path = await apkDownloader(u.url, (p) {
        if (mounted) setState(() => progress = p);
      }, md5: u.md5, size: u.size);
      await apkInstaller(path);
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        setState(() {
          busy = false;
          error = 'تعذر تنزيل التحديث. تحقق من الاتصال وأعد المحاولة.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final u = widget.info;
    return PopScope(
      canPop: !busy,
      child: AlertDialog(
        backgroundColor: AppColors.surface,
        icon: Icon(Icons.system_update_alt_rounded, size: 34, color: AppColors.primary),
        title: const Text('تحديث جديد متوفر', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('وصل التحديث الجديد، نسخة أكثر تطورًا ومع ميزات جديدة.',
              style: TextStyle(fontSize: 14.5, height: 1.6)),
          if (busy) ...[
            const SizedBox(height: 16),
            LinearProgressIndicator(key: const ValueKey('update-progress'), value: progress > 0 ? progress : null),
            const SizedBox(height: 6),
            Text(progress > 0 ? 'جارٍ التنزيل ${(progress * 100).round()}%' : 'جارٍ التنزيل...',
                style: TextStyle(color: AppColors.muted, fontSize: 12.5)),
          ],
          if (error != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(color: AppColors.bad.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(14)),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Icons.error_outline, size: 18, color: AppColors.bad),
                const SizedBox(width: 8),
                Expanded(child: Text(error!, style: TextStyle(color: AppColors.bad, fontSize: 12.5, height: 1.5))),
              ]),
            ),
          ],
        ]),
        actions: [
          if (!busy)
            TextButton(
              key: const ValueKey('update-later'),
              onPressed: () {
                // Put off for this build only: it is offered again for the next.
                unawaited(rememberDeclinedBuild(u.build));
                Navigator.pop(context);
              },
              child: const Text('لاحقًا'),
            ),
          if (!busy)
            FilledButton(
              key: const ValueKey('update-go'),
              onPressed: _go,
              child: Text(error == null ? 'تحديث الآن' : 'إعادة المحاولة'),
            ),
        ],
      ),
    );
  }
}

/// Remembers the build he put off, so it is not asked again until a newer one
/// is published. Shared with the launch check.
Future<void> rememberDeclinedBuild(int build) async {
  try {
    final p = await SharedPreferences.getInstance();
    await p.setInt('update_dismissed_build', build);
  } catch (_) {}
}

Future<int?> declinedBuild() async {
  try {
    final p = await SharedPreferences.getInstance();
    return p.getInt('update_dismissed_build');
  } catch (_) {
    return null;
  }
}

Future<void> showUpdateDialog(BuildContext context, UpdateInfo u) =>
    showDialog<void>(context: context, barrierDismissible: false, builder: (_) => _UpdateDialog(u));

/// Wraps the app. Checks for a newer build on launch, on resume and after
/// sign-in (teacher and student alike), and listens to the "updates" push
/// topic so a release announcement opens the same prompt.
class UpdateWatcher extends StatefulWidget {
  final Widget child;
  const UpdateWatcher({super.key, required this.child});
  @override
  State<UpdateWatcher> createState() => _UpdateWatcherState();
}

class _UpdateWatcherState extends State<UpdateWatcher> with WidgetsBindingObserver {
  bool _showing = false;
  DateTime? _last;
  StreamSubscription<User?>? _auth;
  final _subs = <StreamSubscription<dynamic>>[];

  bool get _enabled => !Platform.environment.containsKey('FLUTTER_TEST');

  @override
  void initState() {
    super.initState();
    if (!_enabled) return;
    WidgetsBinding.instance.addObserver(this);
    _auth = FirebaseAuth.instance.authStateChanges().listen((u) {
      if (u != null) _check(force: true);
    });
    _initPush();
  }

  Future<void> _initPush() async {
    try {
      final m = FirebaseMessaging.instance;
      await m.requestPermission();
      await m.subscribeToTopic('updates');
      _subs.add(FirebaseMessaging.onMessage.listen((_) => _check(force: true)));
      _subs.add(FirebaseMessaging.onMessageOpenedApp.listen((_) => _check(force: true)));
      final first = await m.getInitialMessage();
      if (first != null) _check(force: true);
    } catch (_) {
      // Push is optional: the launch and resume checks still work.
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _check();
  }

  Future<void> _check({bool force = false}) async {
    if (_showing || !mounted) return;
    final now = DateTime.now();
    if (!force && _last != null && now.difference(_last!) < const Duration(minutes: 10)) return;
    _last = now;
    var r = await checkUpdate();
    // A read that failed says nothing about the published build: try again
    // rather than letting a slow or dropped connection pass for "up to date".
    for (var i = 0; r.state == UpdateState.failed && i < 2; i++) {
      await Future<void>.delayed(Duration(seconds: 3 * (i + 1)));
      if (!mounted) return;
      r = await checkUpdate();
    }
    if (r.state == UpdateState.failed) {
      // Still unreachable: leave the slot empty so the next resume or the next
      // launch checks again, instead of recording a check that never happened.
      _last = null;
      return;
    }
    if (r.state != UpdateState.newer || !mounted || _showing) return;
    final declined = await declinedBuild();
    if (declined != null && declined >= r.info!.build) return;
    if (!mounted) return;
    _showing = true;
    await showUpdateDialog(context, r.info!);
    _showing = false;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _auth?.cancel();
    for (final s in _subs) {
      s.cancel();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

