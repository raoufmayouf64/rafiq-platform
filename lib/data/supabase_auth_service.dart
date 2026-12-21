import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide Session;

import '../auth_service.dart';
import '../models.dart';
import '../structure.dart';
import '../verify/card_image.dart';

/// The account layer on Supabase: auth users, one profile row each, and the
/// hash registry that refuses a second account with the same registration
/// number or the same full name.
class SupabaseAuthService implements AuthService {
  SupabaseAuthService({SupabaseClient? client}) : sb = client ?? Supabase.instance.client;

  final SupabaseClient sb;
  final _verified = StreamController<void>.broadcast();

  @override
  Future<List<CatalogEntry>> loadCatalog() async {
    try {
      final rows = await sb.from('catalog').select().limit(300);
      return [
        for (final r in rows)
          CatalogEntry(
            id: (r['id'] ?? '').toString(),
            module: (r['module'] ?? '').toString(),
            specialty: (r['specialty'] ?? '').toString(),
            year: (r['year'] ?? '').toString(),
            groups: [for (final g in (r['groups'] as List? ?? const [])) g.toString()],
            code: (r['code'] ?? '').toString(),
            facultyId: (r['faculty_id'] ?? '').toString(),
            departmentId: (r['department_id'] ?? '').toString(),
            specialtyId: (r['specialty_id'] ?? '').toString(),
          )
      ];
    } catch (_) {
      return const [];
    }
  }

  /// The words a specialty, a year and a group are picked from: the tree the
  /// admin keeps, then every value a published module already carries.
  @override
  Future<CatalogLists> loadLists() async {
    final specs = <String, String>{};
    final groups = <String, String>{};
    void add(Map<String, String> into, String v) {
      final t = v.trim();
      final k = Student.matchKey(t);
      if (t.isNotEmpty && k.isNotEmpty && !into.containsKey(k)) into[k] = t;
    }

    try {
      final st = await StructureSource.load();
      for (final f in st.faculties) {
        for (final b in f.branches) {
          add(specs, b.name);
          for (final g in b.groups) {
            add(groups, g);
          }
        }
        for (final d in f.departments) {
          for (final sp in d.specialties) {
            add(specs, sp.name);
            for (final g in sp.groups) {
              add(groups, g);
            }
          }
        }
      }
    } catch (_) {}
    for (final e in await loadCatalog()) {
      add(specs, e.specialty);
      for (final g in e.groups) {
        add(groups, g);
      }
    }
    return CatalogLists(
      specialties: specs.values.toList(),
      years: kYears,
      groups: groups.values.toList(),
    );
  }

  Account _account(Map<String, dynamic> m) => Account(
        role: (m['role'] ?? '').toString(),
        first: (m['first_name'] ?? '').toString(),
        last: (m['last_name'] ?? '').toString(),
        bac: (m['bac'] ?? '').toString(),
        specialty: (m['specialty'] ?? '').toString(),
        year: (m['year'] ?? '').toString(),
        group: (m['group_name'] ?? '').toString(),
        facultyId: (m['faculty_id'] ?? '').toString(),
        departmentId: (m['department_id'] ?? '').toString(),
        specialtyId: (m['specialty_id'] ?? '').toString(),
        verified: m['verified'] == true,
        approved: m['approved'] != false,
        status: (m['status'] ?? 'active').toString(),
      );

  @override
  Stream<Account?> accountStream(String uid) {
    Timer? t;
    late StreamController<Account?> ctl;
    Future<void> tick() async {
      try {
        final r = await sb.from('profiles').select().eq('id', uid).maybeSingle();
        if (!ctl.isClosed) ctl.add(r == null ? null : _account(r));
      } catch (e) {
        if (!ctl.isClosed) ctl.addError(e);
      }
    }

    ctl = StreamController<Account?>(
      onListen: () {
        tick();
        t = Timer.periodic(const Duration(seconds: 12), (_) => tick());
      },
      onCancel: () => t?.cancel(),
    );
    return ctl.stream;
  }

  @override
  Future<Account?> currentAccount() async {
    final u = sb.auth.currentUser;
    if (u == null) return null;
    final r = await sb.from('profiles').select().eq('id', u.id).maybeSingle();
    return r == null ? null : _account(r);
  }

  @override
  Stream<SignedIn?> sessionStream() => sb.auth.onAuthStateChange.map((e) {
        final u = e.session?.user;
        if (u == null) return null;
        return SignedIn(u.id, DateTime.tryParse(u.createdAt));
      });

  @override
  Future<void> reloadUser() async {}

  @override
  Stream<void> get verifiedEvents => _verified.stream;

  @override
  void notifyVerified() => _verified.add(null);

  @override
  Stream<VerificationState> verificationStream(String uid) {
    Timer? t;
    late StreamController<VerificationState> ctl;
    Future<void> tick() async {
      try {
        final r = await sb
            .from('verifications')
            .select('status, reason')
            .eq('profile_id', uid)
            .maybeSingle();
        if (ctl.isClosed) return;
        if (r == null) {
          ctl.add(VerificationState.none);
        } else {
          final s = (r['status'] ?? 'none').toString();
          ctl.add(VerificationState(
            s == 'approved' ? 'verified' : s,
            (r['reason'] ?? '').toString(),
          ));
        }
      } catch (e) {
        if (!ctl.isClosed) ctl.addError(e);
      }
    }

    ctl = StreamController<VerificationState>(
      onListen: () {
        tick();
        t = Timer.periodic(const Duration(seconds: 15), (_) => tick());
      },
      onCancel: () => t?.cancel(),
    );
    return ctl.stream;
  }

  @override
  Future<void> submitVerification(String uid, Account a, Uint8List jpeg) async {
    final b64 = base64Encode(jpeg);
    if (b64.length > maxCardB64) throw const FormatException('image too large');
    await sb.from('verifications').upsert({
      'profile_id': uid,
      'img': b64,
      'name': '${a.first} ${a.last}',
      'specialty': a.specialty,
      'year': a.year,
      'group_name': a.group,
      'status': 'pending',
      'reason': '',
    }, onConflict: 'profile_id');
  }

  String _hash(String kind, String value) => sha256
      .convert(utf8.encode('rafiq-registry:$kind:${Student.normKey(value)}'))
      .toString();

  Future<bool> _taken(String kind, String value) async {
    if (value.trim().isEmpty) return false;
    try {
      final r = await sb
          .from('registry')
          .select('key_hash')
          .eq('kind', kind)
          .eq('key_hash', _hash(kind, value))
          .maybeSingle();
      return r != null;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> signUp({
    required String role,
    required String first,
    required String last,
    required String email,
    required String password,
    String bac = '',
    String specialty = '',
    String year = '',
    String group = '',
    String facultyId = '',
    String departmentId = '',
    String specialtyId = '',
  }) async {
    if (role == 'student') {
      if (await _taken('r', Student.regKeyOf(bac))) {
        throw const SignUpRefused('رقم التسجيل مستعمل');
      }
      if (await _taken('n', '${first.trim()} ${last.trim()}')) {
        throw const SignUpRefused('اسمك مسجّل من قبل، تواصل مع الأستاذ');
      }
    }
    final res = await sb.auth.signUp(
      email: email.trim().toLowerCase(),
      password: password,
      data: {'role': role, 'first': first.trim(), 'last': last.trim()},
    );
    final uid = res.user?.id ?? '';
    if (uid.isEmpty) throw const SignUpRefused('تعذر إنشاء الحساب. حاول مجدداً.');
    // The trigger wrote the row; his own fields land on top of it.
    await sb.from('profiles').update({
      'first_name': first.trim(),
      'last_name': last.trim(),
      'email': email.trim().toLowerCase(),
      if (role == 'student') ...{
        'bac': Student.regKeyOf(bac),
        'specialty': specialty,
        'year': year,
        'group_name': group,
        'gk': Student.groupKey(group),
        if (facultyId.isNotEmpty) 'faculty_id': facultyId,
        if (departmentId.isNotEmpty) 'department_id': departmentId,
        if (specialtyId.isNotEmpty) 'specialty_id': specialtyId,
      },
    }).eq('id', uid);
    if (role == 'student') {
      // Claim both keys now that the account exists. A failure here must not
      // undo a created account: the profile is what the app reads.
      try {
        if (Student.regKeyOf(bac).isNotEmpty) {
          await sb.from('registry').upsert({
            'kind': 'r',
            'key_hash': _hash('r', Student.regKeyOf(bac)),
            'uid': uid,
          }, onConflict: 'kind,key_hash');
        }
        final nameKey = '${first.trim()} ${last.trim()}';
        if (nameKey.trim().isNotEmpty) {
          await sb.from('registry').upsert({
            'kind': 'n',
            'key_hash': _hash('n', nameKey),
            'uid': uid,
          }, onConflict: 'kind,key_hash');
        }
      } catch (_) {}
    }
  }

  @override
  Future<void> signIn(String email, String password) =>
      sb.auth.signInWithPassword(email: email.trim().toLowerCase(), password: password);

  @override
  Future<void> resetPassword(String email) => sb.auth.resetPasswordForEmail(
        email.trim().toLowerCase(),
        redirectTo: kResetPageUrl,
      );

  @override
  Future<void> changePassword({required String current, required String next}) async {
    final u = sb.auth.currentUser;
    if (u == null || u.email == null) throw StateError('no-session');
    // Re-enter with the current password first, so a phone left open cannot be
    // used to change it silently.
    await sb.auth.signInWithPassword(email: u.email!, password: current);
    await sb.auth.updateUser(UserAttributes(password: next));
  }

  @override
  Future<void> resendVerification() async {
    final e = sb.auth.currentUser?.email;
    if (e == null) return;
    try {
      await sb.auth.resend(type: OtpType.signup, email: e);
    } catch (_) {}
  }

  @override
  Future<bool> refreshVerified() async {
    await sb.auth.refreshSession();
    return sb.auth.currentUser?.emailConfirmedAt != null;
  }

  @override
  Future<void> signOut() => sb.auth.signOut();
}
