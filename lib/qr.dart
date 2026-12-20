import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'data/sb.dart';
import 'data/supabase_qr.dart';

/// Payload of the rotating attendance code: app tag, module code, session
/// id, one-time token.
String qrPayload(String code, String sid, String token) => 'RFQ1|$code|$sid|$token';

class QrParts {
  final String code, sid, token;
  const QrParts(this.code, this.sid, this.token);
}

QrParts? parseQr(String raw) {
  final p = raw.trim().split('|');
  if (p.length != 4 || p[0] != 'RFQ1' || p.any((e) => e.isEmpty)) return null;
  return QrParts(p[1], p[2], p[3]);
}

String newQrToken() {
  const a = 'abcdefghjkmnpqrstuvwxyz23456789';
  final r = Random.secure();
  return String.fromCharCodes(List.generate(16, (_) => a.codeUnitAt(r.nextInt(a.length))));
}

/// Why a check-in failed, for the student.
class CheckInDenied implements Exception {}

/// Live attendance by code. The teacher publishes the current token in
/// portals/{code}/live/current (only the teacher can read it). A student's
/// check-in is accepted by the security rules only when it carries that token.
abstract class QrBackend {
  Future<void> publish(String code, String sid, String token, String prev);
  Future<void> clear(String code);

  /// Registration numbers that checked in to this session.
  Stream<List<String>> checkins(String code, String sid);

  Future<void> checkIn(String code, String reg, String uid, String sid, String token);
}

class FirestoreQr implements QrBackend {
  DocumentReference<Map<String, dynamic>> _live(String code) =>
      FirebaseFirestore.instance.collection('portals').doc(code.trim()).collection('live').doc('current');

  @override
  Future<void> publish(String code, String sid, String token, String prev) =>
      _live(code).set({'sid': sid, 'token': token, 'prev': prev, 'at': DateTime.now().millisecondsSinceEpoch});

  @override
  Future<void> clear(String code) => _live(code).delete();

  @override
  Stream<List<String>> checkins(String code, String sid) => FirebaseFirestore.instance
      .collection('portals')
      .doc(code.trim())
      .collection('checkins')
      .where('sid', isEqualTo: sid)
      .snapshots()
      .map((q) => [for (final d in q.docs) (d.data()['reg'] ?? '').toString()]);

  @override
  Future<void> checkIn(String code, String reg, String uid, String sid, String token) async {
    try {
      await FirebaseFirestore.instance
          .collection('portals')
          .doc(code.trim())
          .collection('checkins')
          .doc('${sid}_${reg.trim()}')
          .set({'sid': sid, 'reg': reg.trim(), 'uid': uid, 'token': token, 'at': DateTime.now().millisecondsSinceEpoch});
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') throw CheckInDenied();
      rethrow;
    }
  }
}

/// In-memory backend for tests and screenshots.
class MemoryQr implements QrBackend {
  String? sid, token, prev;
  final List<String> regs = [];
  final _c = StreamController<void>.broadcast();

  @override
  Future<void> publish(String code, String s, String t, String p) async {
    sid = s;
    token = t;
    prev = p;
  }

  @override
  Future<void> clear(String code) async {
    sid = null;
    token = null;
  }

  @override
  Stream<List<String>> checkins(String code, String s) async* {
    yield List.of(regs);
    await for (final _ in _c.stream) {
      yield List.of(regs);
    }
  }

  @override
  Future<void> checkIn(String code, String reg, String uid, String s, String t) async {
    if (sid != s || (t != token && t != prev)) throw CheckInDenied();
    if (!regs.contains(reg)) regs.add(reg);
    _c.add(null);
  }
}

QrBackend qrBackend = kUseSupabase ? SupabaseQr() : FirestoreQr();
