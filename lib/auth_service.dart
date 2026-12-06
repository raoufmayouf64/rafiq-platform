import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'models.dart';

const _academicMarkers = ['univ', 'edu', 'ens', 'esi', 'cu-', 'ecole', 'usthb', 'ummto'];

bool isValidEmail(String input) =>
    RegExp(r'^[a-z0-9._%+\-]+@([a-z0-9\-]+\.)+[a-z]{2,}$').hasMatch(input.trim().toLowerCase());

/// Client-side check only. The server rule also requires a verified address
/// ending in .dz (proof of mailbox ownership); this check keeps obviously
/// non-academic addresses out at sign-up.
bool isAcademicDzEmail(String input) {
  final e = input.trim().toLowerCase();
  if (!RegExp(r'^[a-z0-9._%+\-]+@([a-z0-9\-]+\.)+dz$').hasMatch(e)) return false;
  return _academicMarkers.any(e.split('@').last.contains);
}

bool isValidBac(String input) => RegExp(r'^[A-Za-z0-9/_\-]{4,24}$').hasMatch(input.trim());

String authError(Object e) {
  if (e is FirebaseAuthException) {
    switch (e.code) {
      case 'email-already-in-use':
        return 'هذا البريد مسجّل بالفعل. سجّل الدخول بدلاً من ذلك.';
      case 'invalid-credential':
      case 'wrong-password':
      case 'user-not-found':
      case 'invalid-email':
        return 'البريد أو كلمة السر غير صحيحة.';
      case 'weak-password':
        return 'كلمة السر ضعيفة. استعمل 8 أحرف على الأقل.';
      case 'too-many-requests':
        return 'محاولات كثيرة. انتظر قليلاً ثم حاول مجدداً.';
      case 'network-request-failed':
        return 'لا يوجد اتصال بالإنترنت.';
      case 'operation-not-allowed':
        return 'تسجيل البريد وكلمة السر غير مفعّل بعد.';
    }
    return 'تعذر تنفيذ العملية (${e.code}).';
  }
  if (e is FirebaseException) {
    if (e.code == 'permission-denied') return 'رفض الخادم حفظ الملف الشخصي (permission-denied).';
    return 'تعذر الحفظ على الخادم (${e.code}).';
  }
  return 'خطأ غير متوقع في التطبيق (${e.runtimeType}).';
}

/// Profile written once at sign-up (the rules forbid later changes), so the
/// role cannot be flipped from a client.
class Account {
  final String role; // teacher | student
  final String first;
  final String last;
  final String bac; // student only, normalised like a portal record key
  final String module, specialty, year, group, tid; // student only, picked from the catalog
  const Account({
    required this.role,
    required this.first,
    required this.last,
    this.bac = '',
    this.module = '',
    this.specialty = '',
    this.year = '',
    this.group = '',
    this.tid = '',
  });

  bool get isStudent => role == 'student';
  String get name => '$first $last'.trim();

  static Account? fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data();
    if (m == null) return null;
    return Account(
      role: (m['role'] ?? '').toString(),
      first: (m['first'] ?? '').toString(),
      last: (m['last'] ?? '').toString(),
      bac: (m['bac'] ?? '').toString(),
      module: (m['module'] ?? '').toString(),
      specialty: (m['specialty'] ?? '').toString(),
      year: (m['year'] ?? '').toString(),
      group: (m['group'] ?? '').toString(),
      tid: (m['tid'] ?? '').toString(),
    );
  }
}

class AuthService {
  final FirebaseAuth? _auth;
  final FirebaseFirestore? _db;
  final Future<List<CatalogEntry>> Function()? catalogLoader;
  AuthService({FirebaseAuth? auth, FirebaseFirestore? db, this.catalogLoader})
      // ignore: prefer_initializing_formals
      : _auth = auth,
        // ignore: prefer_initializing_formals
        _db = db;

  // Lazy so screens can be built in tests without Firebase initialised.
  FirebaseAuth get auth => _auth ?? FirebaseAuth.instance;
  FirebaseFirestore get db => _db ?? FirebaseFirestore.instance;

  /// Courses teachers have published (module, specialty, year, groups).
  Future<List<CatalogEntry>> loadCatalog() async {
    if (catalogLoader != null) return catalogLoader!();
    final q = await db.collection('catalog').limit(300).get();
    return [for (final d in q.docs) CatalogEntry.fromMap(d.id, d.data())];
  }

  final _verified = StreamController<void>.broadcast();

  /// Fires after a successful verification refresh so the gate rebuilds.
  Stream<void> get verifiedEvents => _verified.stream;
  void notifyVerified() => _verified.add(null);

  Stream<Account?> accountStream(String uid) =>
      db.collection('accounts').doc(uid).snapshots().map(Account.fromDoc);

  Future<void> signUp({
    required String role,
    required String first,
    required String last,
    required String email,
    required String password,
    String bac = '',
    CatalogEntry? pick,
    String group = '',
  }) async {
    final cred = await auth.createUserWithEmailAndPassword(email: email.trim().toLowerCase(), password: password);
    final u = cred.user!;
    await u.updateDisplayName('${first.trim()} ${last.trim()}');
    await db.collection('accounts').doc(u.uid).set({
      'role': role,
      'first': first.trim(),
      'last': last.trim(),
      if (role == 'student') ...{
        'bac': Student.regKeyOf(bac),
        'module': pick!.module,
        'specialty': pick.specialty,
        'year': pick.year,
        'group': group,
        'tid': pick.id,
        'gk': Student.groupKey(group),
      },
    });
    await u.sendEmailVerification();
  }

  Future<void> signIn(String email, String password) =>
      auth.signInWithEmailAndPassword(email: email.trim().toLowerCase(), password: password);

  Future<void> resetPassword(String email) => auth.sendPasswordResetEmail(email: email.trim().toLowerCase());

  Future<void> resendVerification() async => auth.currentUser?.sendEmailVerification();

  /// Reloads the user and refreshes the ID token so the rules see
  /// email_verified = true. Returns the new value.
  Future<bool> refreshVerified() async {
    final u = auth.currentUser;
    if (u == null) return false;
    await u.reload();
    await auth.currentUser?.getIdToken(true);
    return auth.currentUser?.emailVerified ?? false;
  }

  Future<void> signOut() => auth.signOut();
}
