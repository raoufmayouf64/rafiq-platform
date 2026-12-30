import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuthException;
import 'package:material_ui/material_ui.dart';

import '../auth_service.dart';
import '../data/sb.dart' show kUseSupabase;
import '../models.dart';
import '../design_system.dart';
import '../theme.dart';
import '../structure.dart';
import 'structure_picker.dart';

/// Sign-up and login for teachers and students (email + password).
class AuthScreen extends StatefulWidget {
  final AuthService service;
  const AuthScreen({super.key, required this.service});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool teacher = true;
  bool signup = false;
  bool busy = false;
  bool hide = true;
  String? error;
  String? info;
  final first = TextEditingController();
  final last = TextEditingController();
  final email = TextEditingController();
  final bac = TextEditingController();
  final pass = TextEditingController();
  CatalogLists lists = const CatalogLists();
  UniStructure structure = UniStructure.empty;
  String facultyId = '', departmentId = '', year = '', specialtyId = '', group = '';
  /// loading | ready | failed. The picker is never silently replaced by a free
  /// text field: while it loads it says so, and if it fails it says that and
  /// offers another try.
  String structureState = 'loading';

  @override
  void initState() {
    super.initState();
    // A refusal the gate just made (wrong role, non-university teacher address)
    // lands here, so the person reads it on the screen he is standing on.
    final refused = loginRefusal.value;
    if (refused != null) {
      error = refused;
      loginRefusal.value = null;
    }
    widget.service.loadLists().then((v) {
      if (mounted) setState(() => lists = v);
    }).catchError((_) {});
    _loadStructure();
  }

  /// The tree is read before anyone signs in: a student must be able to pick
  /// his faculty and department before he has an account.
  Future<void> _loadStructure() async {
    if (mounted) setState(() => structureState = 'loading');
    try {
      final s = await StructureSource.load(force: true);
      if (!mounted) return;
      setState(() {
        structure = s;
        structureState = s.isEmpty ? 'failed' : 'ready';
      });
    } catch (_) {
      if (mounted) setState(() => structureState = 'failed');
    }
  }

  String? _validate() {
    if (signup && (first.text.trim().isEmpty || last.text.trim().isEmpty)) return 'أدخل الاسم واللقب.';
    if (!isValidEmail(email.text)) return 'أدخل بريداً إلكترونياً صحيحاً.';
    if (signup && teacher && !isUniversityEmail(email.text)) return teacherEmailText;
    if (signup && !teacher && !isValidBac(bac.text)) return 'أدخل رقم تسجيل البكالوريا (4 إلى 24 حرفاً أو رقماً).';
    if (signup && !teacher && specialtyId.isNotEmpty && group.isEmpty && structure.groupsOf(specialtyId).isNotEmpty) {
      return 'اختر فوجك من القائمة.';
    }
    if (signup && !teacher && specialtyId.isEmpty) {
      return structureState == 'ready'
          ? 'اختر مسارك من هيكل الجامعة: الكلية والقسم والسنة والتخصص.'
          : 'لم نتمكن من تحميل هيكل الجامعة. أعد المحاولة ثم اختر مسارك.';
    }
    if (pass.text.length < (signup ? 8 : 1)) return signup ? 'كلمة السر 8 أحرف على الأقل.' : 'أدخل كلمة السر.';
    return null;
  }

  Future<void> _submit() async {
    final v = _validate();
    if (v != null) {
      setState(() {
        error = v;
        info = null;
      });
      return;
    }
    setState(() {
      busy = true;
      error = null;
      info = null;
    });
    final picked = structure.specialty(specialtyId);
    try {
      if (signup) {
        await widget.service.signUp(
          role: teacher ? 'teacher' : 'student',
          first: first.text,
          last: last.text,
          email: email.text,
          password: pass.text,
          bac: teacher ? '' : bac.text,
          specialty: picked?.name ?? '',
          year: picked?.year ?? '',
          group: teacher ? '' : group,
          facultyId: facultyId,
          departmentId: departmentId,
          specialtyId: specialtyId,
        );
      } else {
        // The role picked here is a choice, not the account's role. The gate
        // checks it the moment the session appears and turns a mismatch back
        // with a line, so the login screen is never swapped away in silence.
        pendingSignIn.value = SignInIntent(email: email.text.trim());
        try {
          await widget.service.signIn(email.text, pass.text);
        } catch (e) {
          pendingSignIn.value = null;
          rethrow;
        }
      }
    } catch (e) {
      if (mounted) setState(() => error = authError(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _forgot() async {
    if (!kUseSupabase) {
      await Navigator.of(context).push<void>(MaterialPageRoute(
        builder: (_) => ResetEmailScreen(service: widget.service, initialEmail: email.text.trim()),
      ));
      return;
    }
    if (!isValidEmail(email.text)) {
      setState(() {
        error = 'اكتب بريدك في الحقل أولاً.';
        info = null;
      });
      return;
    }
    try {
      await widget.service.resetPassword(email.text);
      if (mounted) {
        setState(() {
          info = 'إن كان هذا البريد مسجلاً، وصلك رابط لإعادة التعيين. افتحه من الهاتف وسيفتح تطبيق رفيق مباشرة لكتابة كلمة السر الجديدة.';
          error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => error = authError(e));
    }
  }

  Widget _field(TextEditingController c, String label, {TextInputType? type, bool ltr = false, Widget? suffix, bool obscure = false, int? max}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: c,
          keyboardType: type,
          obscureText: obscure,
          autocorrect: false,
          enableSuggestions: !obscure && !ltr,
          textDirection: ltr ? TextDirection.ltr : null,
          textAlign: ltr ? TextAlign.left : TextAlign.start,
          maxLength: max,
          decoration: InputDecoration(labelText: label, suffixIcon: suffix, counterText: max == null ? null : ''),
        ),
      );

  /// The tree is the only way in. No free text for the specialty, no year the
  /// student picks himself, and no group field: the year and the branch come
  /// from the node he chooses, and once he chooses it the path is shown as one
  /// read-only line.
  Widget _catalogPickers() {
    if (structureState == 'loading') {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(children: [
          const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
          const SizedBox(width: 10),
          Text('نحمّل هيكل الجامعة...', style: TextStyle(fontFamily: Ds.fontFamily, fontSize: 12.5, color: Ds.muted)),
        ]),
      );
    }
    if (structureState == 'failed') {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: InkWell(
          onTap: _loadStructure,
          borderRadius: const BorderRadius.all(Ds.rCard),
          child: Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: AppColors.warn.withValues(alpha: 0.10),
              borderRadius: const BorderRadius.all(Ds.rCard),
              border: Border.all(color: AppColors.warn.withValues(alpha: 0.35)),
            ),
            child: Row(children: [
              Icon(Icons.error_outline, size: 20, color: AppColors.warn),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('تعذر تحميل هيكل الجامعة',
                      style: TextStyle(fontFamily: Ds.fontFamily, fontWeight: FontWeight.w800, fontSize: 13, color: Ds.ink)),
                  const SizedBox(height: 2),
                  Text('اضغط لإعادة المحاولة. لا يمكن إنشاء الحساب قبل أن يُقرأ الهيكل.',
                      style: TextStyle(fontFamily: Ds.fontFamily, fontSize: 11.5, height: 1.5, color: Ds.muted)),
                ]),
              ),
            ]),
          ),
        ),
      );
    }
    return StructureSelectors(
      structure: structure,
      value: StructurePath(
          facultyId: facultyId, departmentId: departmentId, year: year, specialtyId: specialtyId, group: group),
      onChanged: (v) => setState(() {
        facultyId = v.facultyId;
        departmentId = v.departmentId;
        year = v.year;
        specialtyId = v.specialtyId;
        group = v.group;
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !signup,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && signup) {
          setState(() {
            signup = false;
            error = null;
            info = null;
          });
        }
      },
      child: Scaffold(
      backgroundColor: Ds.page,
      appBar: signup
          ? AppBar(
              backgroundColor: Ds.page,
              elevation: 0,
              leading: IconButton(
                tooltip: 'رجوع',
                icon: const Icon(Icons.arrow_back),
                onPressed: busy
                    ? null
                    : () => setState(() {
                          signup = false;
                          error = null;
                          info = null;
                        }),
              ),
            )
          : null,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Center(child: Image.asset('assets/logo.png', height: 120)),
                const SizedBox(height: 2),
                Text('نظام المتابعة البيداغوجية وإدارة الحضور والتقييمات',
                    textAlign: TextAlign.center, style: Ds.sub),
                const SizedBox(height: 18),
                // The teacher/student choice exists only where an account is
                // being created. At login there is nothing to choose: the
                // account's own role decides where he lands.
                if (signup)
                SegmentedButton<bool>(
                  style: SegmentedButton.styleFrom(
                    backgroundColor: Ds.card,
                    foregroundColor: Ds.ink,
                    selectedBackgroundColor: Ds.teal,
                    selectedForegroundColor: Ds.onTeal,
                    side: BorderSide(color: Ds.line),
                    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Ds.rField)),
                  ),
                  segments: const [
                    ButtonSegment(value: true, label: Text('أستاذ'), icon: Icon(Icons.badge_outlined)),
                    ButtonSegment(value: false, label: Text('طالب'), icon: Icon(Icons.person_outline)),
                  ],
                  selected: {teacher},
                  onSelectionChanged: (s) => setState(() {
                    teacher = s.first;
                    error = null;
                    info = null;
                  }),
                ),
                const SizedBox(height: 16),
                DsCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    DsHead(
                      icon: signup ? Icons.person_add_alt_1_outlined : Icons.login_outlined,
                      title: signup ? 'إنشاء حساب ${teacher ? 'أستاذ' : 'طالب'}' : 'تسجيل الدخول',
                      subtitle: signup ? 'املأ بياناتك.' : 'بالبريد وكلمة السر اللذين سجّلت بهما.',
                    ),
                    const SizedBox(height: 18),
                    if (signup && !teacher) _field(bac, 'رقم التسجيل', ltr: true),
                    if (signup) ...[
                      _field(first, 'الاسم'),
                      _field(last, 'اللقب'),
                    ],
                    _field(email, 'البريد الإلكتروني', type: TextInputType.emailAddress, ltr: true),
                    if (signup && !teacher) _catalogPickers(),
                    _field(pass, 'كلمة السر',
                        ltr: true,
                        obscure: hide,
                        suffix: IconButton(
                          icon: Icon(hide ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                          onPressed: () => setState(() => hide = !hide),
                        )),
                    if (error != null) ...[
                      DsInfoRow(error!, icon: Icons.error_outline),
                      const SizedBox(height: 12),
                    ],
                    if (info != null) ...[
                      DsInfoRow(info!, icon: Icons.mark_email_read_outlined),
                      const SizedBox(height: 12),
                    ],
                    DsPrimary(
                      label: signup ? 'إنشاء الحساب' : 'دخول',
                      busy: busy,
                      onPressed: busy ? null : _submit,
                      icon: signup ? Icons.person_add_alt_1_outlined : Icons.login_outlined,
                    ),
                    const SizedBox(height: 4),
                    if (!signup)
                      DsGhost(label: 'نسيت كلمة السر؟', onPressed: busy ? null : _forgot),
                    DsGhost(
                      label: signup ? 'لدي حساب بالفعل' : 'إنشاء حساب جديد',
                      onPressed: busy
                          ? null
                          : () => setState(() {
                                signup = !signup;
                                error = null;
                                info = null;
                              }),
                    ),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      ),
    ),
    );
  }
}

/// Requests the email link only. The linked page is where a new password
/// is set; this screen does not ask for or handle a password.
class ResetEmailScreen extends StatefulWidget {
  final AuthService service;
  final String initialEmail;
  const ResetEmailScreen({super.key, required this.service, this.initialEmail = ''});

  @override
  State<ResetEmailScreen> createState() => _ResetEmailScreenState();
}

class _ResetEmailScreenState extends State<ResetEmailScreen> {
  late final _email = TextEditingController(text: widget.initialEmail);
  bool _busy = false;
  bool _submitted = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_busy || _submitted) return;
    final address = _email.text.trim().toLowerCase();
    if (!isValidEmail(address)) {
      setState(() => _error = 'أدخل بريداً إلكترونياً صحيحاً.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    var accepted = false;
    String? error;
    try {
      await widget.service.resetPassword(address);
      accepted = true;
    } on FirebaseAuthException catch (e) {
      // Match the response for an existing address without exposing whether
      // this address is registered on projects without enumeration protection.
      if (e.code == 'user-not-found') {
        accepted = true;
      } else {
        error = switch (e.code) {
          'invalid-email' => 'أدخل بريداً إلكترونياً صحيحاً.',
          'network-request-failed' => 'تعذر الاتصال. تحقق من الإنترنت ثم أعد المحاولة.',
          'too-many-requests' => 'محاولات كثيرة. انتظر قليلاً ثم أعد المحاولة.',
          _ => 'تعذر إرسال الرابط الآن. حاول مرة أخرى.',
        };
      }
    } catch (_) {
      error = 'تعذر إرسال الرابط الآن. حاول مرة أخرى.';
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _submitted = accepted;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Ds.page,
        appBar: AppBar(backgroundColor: Ds.page, elevation: 0),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: DsCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    const DsHead(
                      icon: Icons.lock_reset_outlined,
                      title: 'إعادة تعيين كلمة السر',
                      subtitle: 'أدخل بريد حسابك لإرسال رابط إعادة التعيين.',
                    ),
                    const SizedBox(height: 18),
                    TextField(
                      controller: _email,
                      readOnly: _busy || _submitted,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.send,
                      autofillHints: const [AutofillHints.email],
                      autocorrect: false,
                      enableSuggestions: false,
                      textDirection: TextDirection.ltr,
                      textAlign: TextAlign.left,
                      onSubmitted: (_) => _send(),
                      decoration: const InputDecoration(labelText: 'البريد الإلكتروني'),
                    ),
                    const SizedBox(height: 12),
                    if (_error != null) ...[
                      DsInfoRow(_error!, icon: Icons.error_outline),
                      const SizedBox(height: 12),
                    ],
                    if (_submitted) ...[
                      const DsInfoRow(
                        'إذا كان البريد مسجّلاً، سيصلك رابط إعادة التعيين.',
                        icon: Icons.mark_email_read_outlined,
                      ),
                      const SizedBox(height: 12),
                    ],
                    DsPrimary(
                      label: 'إرسال الرابط',
                      icon: Icons.mail_outline,
                      busy: _busy,
                      onPressed: _busy || _submitted ? null : _send,
                    ),
                  ]),
                ),
              ),
            ),
          ),
        ),
      );
}

/// Shown after sign-up until the email link has been used.
class VerifyEmailScreen extends StatefulWidget {
  final AuthService service;
  final String email;
  const VerifyEmailScreen({super.key, required this.service, required this.email});

  @override
  State<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends State<VerifyEmailScreen> {
  bool busy = false;
  String? msg;

  Future<void> _check() async {
    setState(() => busy = true);
    try {
      final ok = await widget.service.refreshVerified();
      if (!mounted) return;
      if (ok) {
        // authStateChanges does not fire on reload; rebuild the gate.
        await widget.service.reloadUser();
        if (mounted) setState(() => msg = 'تم التأكيد. جارٍ الفتح...');
        widget.service.notifyVerified();
      } else {
        setState(() => msg = 'لم يتم التأكيد بعد. افتح الرابط في بريدك ثم اضغط من جديد.');
      }
    } catch (e) {
      if (mounted) setState(() => msg = authError(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _resend() async {
    try {
      await widget.service.resendVerification();
      if (mounted) setState(() => msg = 'أعدنا إرسال الرابط.');
    } catch (e) {
      if (mounted) setState(() => msg = authError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Ds.page,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: DsCard(
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const Align(alignment: AlignmentDirectional.centerStart, child: DsIconTile(Icons.mark_email_unread_outlined, size: 56)),
                  const SizedBox(height: 16),
                  Text('أكّد بريدك الإلكتروني', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: Ds.ink)),
                  const SizedBox(height: 6),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(widget.email, textAlign: TextAlign.left, style: Ds.sub),
                  ),
                  const SizedBox(height: 10),
                  Text('أرسلنا رابط التأكيد. افتحه ثم عد إلى هنا واضغط الزر.', style: Ds.text),
                  if (msg != null) ...[
                    const SizedBox(height: 14),
                    DsInfoRow(msg!),
                  ],
                  const SizedBox(height: 18),
                  DsPrimary(label: busy ? 'جارٍ التحقق...' : 'لقد أكدت بريدي', busy: busy, onPressed: busy ? null : _check, icon: Icons.check),
                  const SizedBox(height: 6),
                  DsGhost(label: 'أعد إرسال الرابط', onPressed: _resend),
                  DsGhost(label: 'تسجيل الخروج', onPressed: widget.service.signOut),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
