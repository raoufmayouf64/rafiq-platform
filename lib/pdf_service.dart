import 'dart:convert';
import 'dart:typed_data';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart' show FileOptions;

import 'data/sb.dart';
import 'models.dart';

/// Talks to the small gatekeeper function in front of the private PDF storage.
/// Every call carries the signed-in user's Firebase token; the function checks
/// the Firestore rules on the user's behalf before it hands out a short-lived
/// link. No storage key is ever in the app.
class PdfApi {
  static PdfApi instance = PdfApi();

  /// Gatekeeper endpoint (public URL, not a secret).
  static const endpoint = String.fromEnvironment('PDF_API', defaultValue: 'https://xabuoumcviblhprrsnhv.supabase.co/functions/v1/pdf-gate');

  Future<Map<String, dynamic>> _call(Map<String, dynamic> body) async {
    if (endpoint.isEmpty) throw StateError('PDF storage is not configured');
    final token = await FirebaseAuth.instance.currentUser?.getIdToken();
    if (token == null) throw StateError('not signed in');
    final r = await http
        .post(Uri.parse(endpoint),
            headers: {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'}, body: jsonEncode(body))
        .timeout(const Duration(seconds: 30));
    if (r.statusCode != 200) throw StateError('pdf api ${r.statusCode}');
    return jsonDecode(r.body) as Map<String, dynamic>;
  }

  /// Student: upload (or replace) the research PDF for this module.
  Future<void> upload(String code, Uint8List bytes) async {
    if (kUseSupabase) {
      final me = sb.auth.currentUser?.id ?? '';
      if (me.isEmpty) throw StateError('not signed in');
      final p = await sb.from('profiles').select('bac').eq('id', me).maybeSingle();
      final reg = Student.regKeyOf((p?['bac'] ?? '').toString());
      if (reg.isEmpty) throw StateError('no registration number');
      await sb.storage.from('research').uploadBinary(
            '${code.trim()}/$reg/research.pdf',
            bytes,
            fileOptions: const FileOptions(contentType: 'application/pdf', upsert: true),
          );
      return;
    }
    final res = await _call({'action': 'upload', 'code': code});
    final r = await http
        .put(Uri.parse(res['url'] as String), headers: {'Content-Type': 'application/pdf'}, body: bytes)
        .timeout(const Duration(minutes: 3));
    if (r.statusCode >= 300) throw StateError('upload ${r.statusCode}');
  }

  /// Teacher: a 60-second link to one student's PDF.
  Future<Uri> viewUrl(String code, String reg) async {
    if (kUseSupabase) {
      final signed = await sb.storage.from('research').createSignedUrl(
            '${code.trim()}/${Student.regKeyOf(reg)}/research.pdf',
            60,
          );
      return Uri.parse(signed);
    }
    final res = await _call({'action': 'view', 'code': code, 'reg': reg});
    return Uri.parse(res['url'] as String);
  }
}
