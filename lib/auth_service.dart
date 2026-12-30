import 'dart:async';

import 'package:flutter/foundation.dart';
import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'models.dart';
import 'signin_error.dart';
import 'verify/card_image.dart';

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

/// The university's own mail domain, subdomains included. Only real accounts
/// use it (univ-msila.dz); nothing else does, so nothing else counts.
bool isUniversityEmail(String input) => RegExp(
      r'^[^@\s]+@([a-z0-9-]+\.)*univ-msila\.dz$',
      caseSensitive: false,
    ).hasMatch(input.trim());

/// Where a password-recovery link lands. It has to be a page that opens in a
/// phone browser and lets the person type a new password: the app cannot open
/// it, and Supabase's default localhost address is a dead page on a phone.
/// The page is web/reset.html in this repository, served pinned to the commit
/// that holds it. Changing the page means changing this line with it.
const String kResetPageUrl =
    'https://raw.githack.com/raoufmayouf64/rafiq-platform/4f787ab58ad13940cb647e442b42a6ed07b34621/web/reset.html';

/// What a teacher sees when the address is not a university one.
const teacherEmailText = 'حساب الأستاذ يتطلب بريداً جامعياً على نطاق univ-msila.dz.';

/// What the gate must say before it lets this account through, given the role
/// and the address typed on the login screen. Empty when nothing is wrong.
String signInRefusal({required bool teacher, required String email, required String role}) {
  final wrongRole = roleMismatchText(teacher: teacher, role: role);
  if (wrongRole.isNotEmpty) return wrongRole;
  if (teacher && !isUniversityEmail(email)) return teacherEmailText;
  return '';
}

/// The sign-in in flight, as the login screen typed it. The gate reads it the
/// moment a session appears, so a role that does not match is refused while the
/// login screen is still the one on screen.
class SignInIntent {
  /// Only the address that was typed. The role is never sent from the login
  /// screen: the account's own role decides where it lands.
  final String email;
  const SignInIntent({required this.email});
}

final ValueNotifier<SignInIntent?> pendingSignIn = ValueNotifier<SignInIntent?>(null);

/// The line the login screen shows on its next build, put there by the gate
/// after it turned a mismatched sign-in away. Taken once and cleared.
final ValueNotifier<String?> loginRefusal = ValueNotifier<String?>(null);

/// The line shown when the account's real role is not the role picked on the
/// login screen. Empty when they agree.
String roleMismatchText({required bool teacher, required String role}) {
  // A manager runs the platform from either tab: the role guard is about a
  // student walking into the teacher side, not about the account that decides.
  if (role == 'admin') return '';
  if (role == (teacher ? 'teacher' : 'student')) return '';
  final actual = role == 'teacher' ? 'أستاذ' : role == 'student' ? 'طالب' : 'حساب إدارة';
  return 'هذا حساب $actual — بدّل الدور إلى $actual، ومن بعد سجّل الدخول.';
}

bool isValidBac(String input) => RegExp(r'^[A-Za-z0-9/_\-]{4,24}$').hasMatch(input.trim());

/// A refusal that is not a Firebase code: the screen shows its text as it is.
class SignUpRefused implements Exception {
  final String message;
  const SignUpRefused(this.message);
  @override
  String toString() => message;
}

String authError(Object e) {
  if (e is SignUpRefused) return e.message;
  // The database trigger refuses a teacher profile on a non-university address.
  if (e.toString().contains('HIS_TEACHER_NEEDS_UNIVERSITY_EMAIL')) return teacherEmailText;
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
  // A refusal that came back from the server, or a socket that never reached
  // it, in the words the sign-in mapper uses. Only a genuinely unknown failure
  // falls through, and even that one says what happened without blaming the
  // connection for a refusal.
  // The two refusals a sign-up meets on Supabase, said as they are.
  final low = e.toString().toLowerCase();
  if (low.contains('already registered') || low.contains('user_already_exists')) {
    return 'هذا البريد مسجّل بالفعل. سجّل الدخول بدلاً من ذلك.';
  }
  if (low.contains('password should be at least') || low.contains('weak password')) {
    return 'كلمة السر ضعيفة. استعمل 8 أحرف على الأقل.';
  }
  final signIn = classifySignIn(e);
  if (signIn != SignInFailure.unknown) return signInFailureText(signIn);
  return 'ما قدرناش نكملو العملية. عاود جرّب، وإن تكرر أرسل لنا هذه الرسالة: (${e.runtimeType}).';
}

/// Profile written once at sign-up (the rules forbid later changes), so the
/// role cannot be flipped from a client.
class Account {
  final String role; // teacher | student
  final String first;
  final String last;
  final String bac; // student only, normalised like a portal record key
  final String module, specialty, year, group, tid; // student only, picked from the catalog
  /// Where his specialty sits in the university tree. Empty for an account made
  /// before the structure, or one whose specialty is not in it: the text above
  /// keeps deciding in that case.
  final String facultyId, departmentId, specialtyId;
  final bool verified; // student card accepted by a reviewer (students only)
  final bool approved; // teacher accepted by an admin (teachers only)
  final String status; // active | suspended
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
    this.facultyId = '',
    this.departmentId = '',
    this.specialtyId = '',
    this.verified = false,
    this.approved = false,
    this.status = 'active',
  });

  bool get isStudent => role == 'student';
  bool get isTeacher => role == 'teacher';
  bool get isAdmin => role == 'admin';
  bool get suspended => status == 'suspended';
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
      facultyId: (m['facultyId'] ?? '').toString(),
      departmentId: (m['departmentId'] ?? '').toString(),
      specialtyId: (m['specialtyId'] ?? '').toString(),
      verified: m['verified'] == true,
      approved: m['approved'] != false,
      status: (m['status'] ?? 'active').toString(),
    );
  }
}

/// Where a student's card check stands. status: none | pending | rejected | verified.
class VerificationState {
  final String status;
  final String reason;
  const VerificationState(this.status, [this.reason = '']);
  static const none = VerificationState('none');
}

/// Who is signed in, as the app needs him: an id and when the account opened.
class SignedIn {
  final String uid;
  final DateTime? created;
  const SignedIn(this.uid, this.created);
}

/// The account layer, whichever database is behind it.
abstract class AuthService {
  Future<List<CatalogEntry>> loadCatalog();
  Future<CatalogLists> loadLists();
  Stream<Account?> accountStream(String uid);
  /// The account of whoever is signed in now, or null if nobody is.
  Future<Account?> currentAccount();
  Stream<SignedIn?> sessionStream();
  Future<void> reloadUser();
  Stream<void> get verifiedEvents;
  void notifyVerified();
  Stream<VerificationState> verificationStream(String uid);
  Future<void> submitVerification(String uid, Account a, Uint8List jpeg);
  Future<void> signUp({
    required String role,
    required String first,
    required String last,
    required String email,
    required String password,
    String bac,
    String specialty,
    String year,
    String group,
    String facultyId,
    String departmentId,
    String specialtyId,
  });
  Future<void> signIn(String email, String password);
  Future<void> resetPassword(String email);
  Future<void> changePassword({required String current, required String next});
  Future<void> resendVerification();
  Future<bool> refreshVerified();
  Future<void> signOut();
}

/// The address the email link returns to. It must be an authorized domain in
/// the Firebase project; the project's own Hosting domain always is.
const String resetContinueUrl = 'https://rafiq-platform-cad61.firebaseapp.com';

class FirebaseAuthService implements AuthService {
  final FirebaseAuth? _auth;
  final FirebaseFirestore? _db;
  final Future<List<CatalogEntry>> Function()? catalogLoader;
  final Future<CatalogLists> Function()? listsLoader;
  FirebaseAuthService({FirebaseAuth? auth, FirebaseFirestore? db, this.catalogLoader, this.listsLoader})
      // ignore: prefer_initializing_formals
      : _auth = auth,
        // ignore: prefer_initializing_formals
        _db = db;

  // Lazy so screens can be built in tests without Firebase initialised.
  FirebaseAuth get auth => _auth ?? FirebaseAuth.instance;
  FirebaseFirestore get db => _db ?? FirebaseFirestore.instance;

  /// Courses teachers have published (module, specialty, year, groups).
  @override
  Future<List<CatalogEntry>> loadCatalog() async {
    if (catalogLoader != null) return catalogLoader!();
    final q = await db.collection('catalog').limit(300).get();
    return [for (final d in q.docs) CatalogEntry.fromMap(d.id, d.data())];
  }

  /// The values a specialty, a year and a group are picked from, so a student
  /// and a teacher choose the same words.
  @override
  Future<CatalogLists> loadLists() async {
    if (listsLoader != null) return listsLoader!();
    return loadPlatformLists(db: db);
  }

  final _verified = StreamController<void>.broadcast();

  /// Fires after a successful verification refresh so the gate rebuilds.
  @override
  Stream<void> get verifiedEvents => _verified.stream;
  @override
  void notifyVerified() => _verified.add(null);

  @override
  Stream<Account?> accountStream(String uid) =>
      db.collection('accounts').doc(uid).snapshots().map(Account.fromDoc);

  @override
  Future<Account?> currentAccount() async {
    final u = auth.currentUser;
    if (u == null) return null;
    return Account.fromDoc(await db.collection('accounts').doc(u.uid).get());
  }

  /// The duplicate registry: one document per registration number and one per
  /// full name, keyed by a hash so the collection itself leaks nothing. A hash
  /// of the same value always lands on the same document, which is exactly what
  /// "already used" means.
  DocumentReference<Map<String, dynamic>> _regDoc(String kind, String value) {
    final h = sha256.convert(utf8.encode('rafiq-registry:$kind:${Student.normKey(value)}')).toString();
    return db.collection('registry').doc('${kind}_$h');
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
    // Two refusals before anything is created: the same registration number
    // cannot open a second account, and the same full name is not signed up
    // twice. A genuine second student with the same name is added by his
    // teacher from the roster, which is the way in for that case.
    if (role == 'student') {
      final regKey = Student.regKeyOf(bac);
      final nameKey = Student.normKey('${first.trim()} ${last.trim()}');
      if (regKey.isNotEmpty) {
        final taken = await _regDoc('r', regKey).get();
        if (taken.exists) throw const SignUpRefused('رقم التسجيل مستعمل');
      }
      if (nameKey.isNotEmpty) {
        final taken = await _regDoc('n', nameKey).get();
        if (taken.exists) throw const SignUpRefused('اسمك مسجّل من قبل، تواصل مع الأستاذ');
      }
    }
    final cred = await auth.createUserWithEmailAndPassword(email: email.trim().toLowerCase(), password: password);
    final u = cred.user!;
    await u.updateDisplayName('${first.trim()} ${last.trim()}');
    await db.collection('accounts').doc(u.uid).set({
      'role': role,
      'first': first.trim(),
      'last': last.trim(),
      'email': email.trim().toLowerCase(),
      // A teacher waits for an admin's approval; the rules refuse him until then.
      if (role == 'teacher') 'approved': false,
      if (role == 'student') ...{
        'bac': Student.regKeyOf(bac),
        'specialty': specialty,
        'year': year,
        'group': group,
        'gk': Student.groupKey(group),
        if (facultyId.isNotEmpty) 'facultyId': facultyId,
        if (departmentId.isNotEmpty) 'departmentId': departmentId,
        if (specialtyId.isNotEmpty) 'specialtyId': specialtyId,
      },
    });
    if (role == 'student') {
      // Claim both keys now that the account exists. A failure here must not
      // undo a created account: the profile is what the app reads.
      try {
        final regKey = Student.regKeyOf(bac);
        final nameKey = Student.normKey('${first.trim()} ${last.trim()}');
        if (regKey.isNotEmpty) {
          await _regDoc('r', regKey).set({'uid': u.uid, 'at': FieldValue.serverTimestamp()});
        }
        if (nameKey.isNotEmpty) {
          await _regDoc('n', nameKey).set({'uid': u.uid, 'at': FieldValue.serverTimestamp()});
        }
      } catch (_) {}
    }
    // No email link for anyone: a student's card photo and the admin's
    // attestation open his account, and a teacher waits for the admin's
    // approval. The rules no longer ask for a confirmed mailbox.
  }

  @override
  Future<void> signIn(String email, String password) =>
      auth.signInWithEmailAndPassword(email: email.trim().toLowerCase(), password: password);

  @override
  Future<void> resetPassword(String email) => auth.sendPasswordResetEmail(
        email: email.trim().toLowerCase(),
        // The link in the email opens the app itself, so the person sets the new
        // password on the app's own Arabic screen instead of a web page.
        actionCodeSettings: ActionCodeSettings(
          url: resetContinueUrl,
          handleCodeInApp: true,
          androidPackageName: 'com.rafiq.platform',
          androidInstallApp: false,
          androidMinimumVersion: '1',
        ),
      );

  /// Changes the signed-in manager's password. Firebase only allows it shortly
  /// after a sign-in, so the current password is used to re-enter first.
  @override
  Future<void> changePassword({required String current, required String next}) async {
    final u = auth.currentUser;
    if (u == null) throw StateError('no-session');
    final email = u.email ?? '';
    if (email.isEmpty) throw StateError('no-email');
    await u.reauthenticateWithCredential(EmailAuthProvider.credential(email: email, password: current));
    await u.updatePassword(next);
  }

  @override
  Future<void> resendVerification() async => auth.currentUser?.sendEmailVerification();

  /// Reloads the user and refreshes the ID token so the rules see
  /// email_verified = true. Returns the new value.
  @override
  Future<bool> refreshVerified() async {
    final u = auth.currentUser;
    if (u == null) return false;
    await u.reload();
    await auth.currentUser?.getIdToken(true);
    return auth.currentUser?.emailVerified ?? false;
  }

  @override
  Stream<VerificationState> verificationStream(String uid) => db.collection('verifications').doc(uid).snapshots().map((d) {
        final m = d.data();
        if (m == null) return VerificationState.none;
        return VerificationState((m['status'] ?? 'none').toString(), (m['reason'] ?? '').toString());
      });

  /// Sends the student's card photo for review. Replaces any earlier one.
  @override
  Future<void> submitVerification(String uid, Account a, Uint8List jpeg) {
    final b64 = base64Encode(jpeg);
    if (b64.length > maxCardB64) throw const FormatException('image too large');
    return db.collection('verifications').doc(uid).set({
      'img': b64,
      'name': '${a.first} ${a.last}',
      'specialty': a.specialty,
      'year': a.year,
      'group': a.group,
      'status': 'pending',
      'reason': '',
      'submittedAt': FieldValue.serverTimestamp(),
    });
  }

  @override
  Stream<SignedIn?> sessionStream() =>
      auth.authStateChanges().map((u) => u == null ? null : SignedIn(u.uid, u.metadata.creationTime));

  @override
  Future<void> reloadUser() async => auth.currentUser?.reload();

  @override
  Future<void> signOut() => auth.signOut();
}

/// The values a specialty, a year and a group are picked from: the admin's own
/// platform list first, then every value a published module already carries.
/// A teacher publishing a module and a student signing up read the same list,
/// so the two sides cannot drift apart by typing one specialty two ways.
/// Never throws: with nothing readable the fields fall back to typing.
Future<CatalogLists> loadPlatformLists({FirebaseFirestore? db}) async {
  final store = db ?? FirebaseFirestore.instance;
  final specs = <String, String>{};
  final years = <String, String>{};
  final groups = <String, String>{};
  void add(Map<String, String> into, String v) {
    final t = v.trim();
    final k = Student.matchKey(t);
    if (t.isNotEmpty && k.isNotEmpty && !into.containsKey(k)) into[k] = t;
  }

  try {
    final d = await store.collection('platform').doc('catalog').get();
    final m = d.data() ?? const <String, dynamic>{};
    for (final v in ((m['specialties'] as List?) ?? const [])) {
      add(specs, v.toString());
    }
    for (final v in ((m['years'] as List?) ?? const [])) {
      add(years, v.toString());
    }
    for (final v in ((m['groups'] as List?) ?? const [])) {
      add(groups, v.toString());
    }
  } catch (_) {}
  try {
    final q = await store.collection('catalog').limit(300).get();
    for (final d in q.docs) {
      final e = CatalogEntry.fromMap(d.id, d.data());
      add(specs, e.specialty);
      add(years, e.year);
      for (final g in e.groups) {
        add(groups, g);
      }
    }
  } catch (_) {}
  return CatalogLists(
    specialties: specs.values.toList(),
    years: years.isEmpty ? kYears : years.values.toList(),
    groups: groups.values.toList(),
  );
}
