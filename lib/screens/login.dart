import 'package:material_ui/material_ui.dart';

import '../auth_service.dart';
import '../models.dart';
import '../design_system.dart';
import '../theme.dart';
import '../widgets.dart';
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
  final specialty = TextEditingController();
  final group = TextEditingController();
  final year = TextEditingController();
  final pass = TextEditingController();
  CatalogLists lists = const CatalogLists();
  UniStructure structure = UniStructure.empty;
  String facultyId = '', departmentId = '', specialtyId = '';
  /// loading | ready | failed. The picker is never silently replaced by a free
  /// text field: while it loads it says so, and if it fails it says that and
  /// offers another try.
  String structureState = 'loading';

  @override
  void initState() {
    super.initState();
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
    if (signup && teacher && !isAcademicDzEmail(email.text)) {
      return 'الأستاذ يسجّل ببريده الجامعي (مثل name@univ-xxx.dz).';
    }
    if (signup && !teacher && !isValidBac(bac.text)) return 'أدخل رقم تسجيل البكالوريا (4 إلى 24 حرفاً أو رقماً).';
    if (signup && !teacher) {
      if (specialty.text.trim().isEmpty || year.text.trim().isEmpty || Student.groupKey(group.text).isEmpty) {
        return 'اكتب التخصص والفوج والسنة.';
      }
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
    try {
      if (signup) {
        await widget.service.signUp(
          role: teacher ? 'teacher' : 'student',
          first: first.text,
          last: last.text,
          email: email.text,
          password: pass.text,
          bac: teacher ? '' : bac.text,
          specialty: teacher ? '' : specialty.text.trim(),
          year: teacher ? '' : year.text.trim(),
          group: teacher ? '' : group.text.trim(),
          facultyId: teacher ? '' : facultyId,
          departmentId: teacher ? '' : departmentId,
          specialtyId: teacher ? '' : specialtyId,
        );
      } else {
        await widget.service.signIn(email.text, pass.text);
      }
    } catch (e) {
      if (mounted) setState(() => error = authError(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _forgot() async {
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
          info = 'أرسلنا رابط إعادة التعيين إلى بريدك إن كان مسجلاً.';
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

  Widget _catalogPickers() {
    final picked = structure.pathOf(specialtyId);
    return Column(children: [
      if (structureState == 'loading')
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(children: [
            const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
            const SizedBox(width: 10),
            Text('نحمّل هيكل الجامعة...', style: TextStyle(fontFamily: Ds.fontFamily, fontSize: 12.5, color: Ds.muted)),
          ]),
        )
      else if (structureState == 'failed')
        Padding(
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
                    Text('اضغط لإعادة المحاولة. أو اكتب تخصصك وسنتك أسفله حتى لا يتوقف تسجيلك.',
                        style: TextStyle(fontFamily: Ds.fontFamily, fontSize: 11.5, height: 1.5, color: Ds.muted)),
                  ]),
                ),
              ]),
            ),
          ),
        )
      else
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: InkWell(
            borderRadius: const BorderRadius.all(Ds.rCard),
            onTap: () async {
              final o = await pickStructureSpecialty(context, structure, facultyId: facultyId, departmentId: departmentId);
              if (o == null) return;
              setState(() {
                facultyId = o.facultyId;
                departmentId = o.departmentId;
                specialtyId = o.specialty.id;
                specialty.text = o.specialty.name;
                if (o.specialty.year.isNotEmpty) year.text = o.specialty.year;
              });
            },
            child: Container(
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: Ds.pale,
                borderRadius: const BorderRadius.all(Ds.rCard),
                border: Border.all(color: Ds.line),
              ),
              child: Row(children: [
                Icon(Icons.account_balance_outlined, size: 20, color: Ds.teal),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(picked.isEmpty ? 'اختر تخصصك من هيكل الجامعة' : picked,
                        style: TextStyle(
                            fontFamily: Ds.fontFamily,
                            fontSize: 13,
                            fontWeight: picked.isEmpty ? FontWeight.w600 : FontWeight.w800,
                            color: picked.isEmpty ? Ds.muted : Ds.ink,
                            height: 1.5)),
                    const SizedBox(height: 2),
                    Text(picked.isEmpty ? 'كلية ← قسم ← سنة ← شعبة' : 'اضغط للتغيير',
                        style: TextStyle(fontFamily: Ds.fontFamily, fontSize: 11.5, color: Ds.muted)),
                  ]),
                ),
                Icon(Icons.chevron_left, size: 18, color: Ds.muted),
              ]),
            ),
          ),
        ),
      PickOrType(controller: specialty, label: 'التخصص', hint: 'مثال: علوم انسانية', options: lists.specialties),
      PickOrType(controller: group, label: 'الفوج', hint: 'مثال: فوج 1 أو مجموعة أ', options: lists.groups, max: 40),
      PickOrType(controller: year, label: 'السنة', hint: 'مثال: ليسانس 1', options: lists.years, max: 40),
      Padding(
        padding: EdgeInsets.only(bottom: 12),
        child: Text('بعد التسجيل يصل طلبك إلى الأستاذ، وبعد موافقته ترى نتائجك.',
            style: TextStyle(color: AppColors.muted, fontSize: 12.5)),
      ),
    ]);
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
                // The teacher/student choice picks the sign-up form only: at
                // login the account itself decides where the user lands.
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
                      subtitle: signup
                          ? 'املأ بياناتك، ثم نرسل رابط التأكيد إلى بريدك.'
                          : 'بالبريد وكلمة السر اللذين سجّلت بهما.',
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
                    if (signup && teacher)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Text('سنرسل رابط تأكيد إلى بريدك الجامعي. لا يمكن استعمال الحساب قبل التأكيد.', style: Ds.sub),
                      ),
                    if (signup && !teacher)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Text('بعد إنشاء الحساب نصوّر بطاقة الطالب. رقم التسجيل يربط حسابك بنتائجك، والإدارة توثّق حسابك قبل فتحه.', style: Ds.sub),
                      ),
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
        await widget.service.auth.currentUser?.reload();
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
