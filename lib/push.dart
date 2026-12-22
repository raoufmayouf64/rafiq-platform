import 'dart:async';
import 'dart:io' show Platform;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/sb.dart';

/// The app's one messenger, so a notification that arrives while the app is
/// open can say so on whatever screen is showing.
final pushMessenger = GlobalKey<ScaffoldMessengerState>();

/// Where a notification leads once it is tapped.
///
/// The server names the event in the payload, never a screen: the app decides
/// what to open, so a build that predates a new kind of notification still
/// opens something sensible instead of nothing.
enum PushEvent { joinRequest, joinApproved, mark, absence, teacherApproved, other }

PushEvent pushEventOf(String? kind) => switch (kind) {
      'join_request' => PushEvent.joinRequest,
      'join_approved' => PushEvent.joinApproved,
      'mark' => PushEvent.mark,
      'absence' => PushEvent.absence,
      'teacher_approved' => PushEvent.teacherApproved,
      _ => PushEvent.other,
    };

/// The phone's own address, kept on the server so a notification can find this
/// install while the app is closed.
///
/// The row lives in `devices`, the table the trial app left behind: one row per
/// account and token, readable and writable by that account only. Nothing here
/// runs in a test build or without a session.
class PushRegistrar {
  PushRegistrar(this.uid);

  final String uid;
  StreamSubscription<String>? _refresh;
  StreamSubscription<RemoteMessage>? _opened;
  StreamSubscription<RemoteMessage>? _foreground;
  bool _started = false;

  Future<void> start() async {
    if (_started || uid.isEmpty) return;
    _started = true;
    try {
      final m = FirebaseMessaging.instance;
      final permission = await m.requestPermission();
      if (permission.authorizationStatus == AuthorizationStatus.denied) await _sayBlocked();
      await m.subscribeToTopic('updates');
      final t = await m.getToken();
      if (t != null && t.isNotEmpty) await save(t);
      _refresh = m.onTokenRefresh.listen(save);
      _opened = FirebaseMessaging.onMessageOpenedApp.listen((m) {
        PushBus.open(m);
        final line = pushLine(m);
        if (line.isNotEmpty) {
          pushMessenger.currentState?.showSnackBar(SnackBar(content: Text(line)));
        }
      });
      _foreground = FirebaseMessaging.onMessage.listen(_whileOpen);
      final cold = await m.getInitialMessage();
      if (cold != null) PushBus.open(cold);
    } catch (_) {
      // A phone that cannot register still works: every screen reads from the
      // server when it opens, so a missed registration costs a notification
      // and nothing else.
    }
  }

  /// Says it once, the first time the phone refuses notifications. A person
  /// who turned them off cannot be told by a notification that he turned them
  /// off, so the app says it in the open.
  Future<void> _sayBlocked() async {
    try {
      final p = await SharedPreferences.getInstance();
      if (p.getBool('push_blocked_said') == true) return;
      await p.setBool('push_blocked_said', true);
    } catch (_) {
      return;
    }
    pushMessenger.currentState?.showSnackBar(const SnackBar(
      content: Text('الإشعارات مقفولة في الهاتف. فعّلها من إعدادات التطبيق باش توصلك.'),
      duration: Duration(seconds: 6),
    ));
  }

  /// One row per (account, token). Written on launch and whenever the token
  /// changes, so a reinstall replaces its old address instead of piling up.
  Future<void> save(String token) async {
    if (token.isEmpty) return;
    if (!kUseSupabase) {
      // One document per account: the latest token is the one that matters,
      // and a reinstall replaces it instead of piling up.
      try {
        await FirebaseFirestore.instance.collection('devices').doc(uid).set({
          'token': token,
          'platform': Platform.isAndroid ? 'android' : 'ios',
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      } catch (_) {
        // The address is a convenience; a failed write is retried next launch.
      }
      return;
    }
    final now = DateTime.now().toUtc().toIso8601String();
    try {
      final row = await sb
          .from('devices')
          .select('id')
          .eq('teacher_id', uid)
          .eq('token', token)
          .limit(1);
      if (row.isEmpty) {
        await sb.from('devices').insert({
          'teacher_id': uid,
          'token': token,
          'platform': Platform.isAndroid ? 'android' : 'ios',
          'updated_at': now,
        });
      } else {
        await sb.from('devices').update({'updated_at': now}).eq('id', row.first['id']);
      }
    } catch (_) {
      // The address is a convenience; a write that fails is retried on the
      // next launch rather than shown to the person using the app.
    }
  }

  /// A push that lands while the app is open has no tray icon of its own, so
  /// the app says it once, in the same one line the tray would have shown.
  void _whileOpen(RemoteMessage m) {
    PushBus.show(m);
    final line = pushLine(m);
    if (line.isEmpty) return;
    pushMessenger.currentState?.showSnackBar(SnackBar(content: Text(line)));
  }

  Future<void> stop() async {
    await _refresh?.cancel();
    await _opened?.cancel();
    await _foreground?.cancel();
    _refresh = null;
    _opened = null;
    _foreground = null;
    _started = false;
  }
}

/// Keeps the registration tied to the signed-in session.
class PushLink extends StatefulWidget {
  const PushLink({super.key, required this.uid, required this.child});

  final String uid;
  final Widget child;

  @override
  State<PushLink> createState() => _PushLinkState();
}

class _PushLinkState extends State<PushLink> {
  PushRegistrar? _reg;

  @override
  void initState() {
    super.initState();
    _bind();
  }

  @override
  void didUpdateWidget(PushLink old) {
    super.didUpdateWidget(old);
    if (old.uid != widget.uid) {
      _reg?.stop();
      _bind();
    }
  }

  void _bind() {
    final r = PushRegistrar(widget.uid);
    _reg = r;
    r.start();
  }

  @override
  void dispose() {
    _reg?.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// A tapped notification and a foreground one both land here: the app has one
/// place that decides what a push means, whichever screen is on top.
class PushBus {
  static final opened = StreamController<PushEvent>.broadcast();
  static final arrived = StreamController<RemoteMessage>.broadcast();

  static void open(RemoteMessage m) {
    if (!opened.isClosed) opened.add(pushEventOf(m.data['kind']?.toString()));
  }

  static void show(RemoteMessage m) {
    if (!arrived.isClosed) arrived.add(m);
  }
}

/// One line from a message, for the banner a foreground push shows.
String pushLine(RemoteMessage m) {
  final n = m.notification;
  final title = (n?.title ?? m.data['title'] ?? '').toString().trim();
  final body = (n?.body ?? m.data['body'] ?? '').toString().trim();
  if (title.isEmpty) return body;
  if (body.isEmpty) return title;
  return '$title — $body';
}
