import 'package:material_ui/material_ui.dart';

import '../auth_service.dart';
import '../brand.dart';
import '../models.dart';
import '../theme.dart';

/// The catalog entry a student picked. Teachers pick nothing, so this must
/// not touch the catalog for them (it was never loaded).
Future<CatalogEntry?> resolvePick({required bool teacher, Future<List<CatalogEntry>>? catalog, String? moduleId}) async {
  if (teacher) return null;
  return (await catalog!).firstWhere((e) => e.id == moduleId);
}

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
  Future<List<CatalogEntry>>? catalog;
  String? specialty, year, moduleId, group;
  final pass = TextEditingController();

  String? _validate() {
    if (signup && (first.text.trim().isEmpty || last.text.trim().isEmpty)) return 'أدخل الاسم واللقب.';
    if (!isValidEmail(email.text)) return 'أدخل بريداً إلكترونياً صحيحاً.';
    if (signup && teacher && !isAcademicDzEmail(email.text)) {
      return 'الأستاذ يسجّل ببريده الجامعي (مثل name@univ-xxx.dz).';
    }
    if (signup && !teacher && !isValidBac(bac.text)) return 'أدخل رقم تسجيل البكالوريا (4 إلى 24 حرفاً أو رقماً).';
    if (signup && !teacher) {
      if (specialty == null || year == null || moduleId == null || group == null) {
        return 'اختر التخصص والسنة والمقياس والفوج.';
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
        final pick = await resolvePick(teacher: teacher, catalog: catalog, moduleId: moduleId);
        await widget.service.signUp(
          role: teacher ? 'teacher' : 'student',
          first: first.text,
          last: last.text,
          email: email.text,
          password: pass.text,
          bac: teacher ? '' : bac.text,
          pick: pick,
          group: teacher ? '' : (group ?? ''),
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

  Widget _field(TextEditingController c, String label, {TextInputType? type, bool ltr = false, Widget? suffix, bool obscure = false}) =>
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
          decoration: InputDecoration(labelText: label, suffixIcon: suffix),
        ),
      );

  Widget _dd(String label, String? value, List<(String, String)> items, void Function(String?)? on) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: DropdownButtonFormField<String>(
          key: ValueKey('$label-${items.length}-$value'),
          initialValue: value,
          isExpanded: true,
          decoration: InputDecoration(labelText: label),
          items: [for (final i in items) DropdownMenuItem(value: i.$1, child: Text(i.$2))],
          onChanged: on,
        ),
      );

  Widget _catalogPickers() {
    catalog ??= widget.service.loadCatalog();
    return FutureBuilder<List<CatalogEntry>>(
      future: catalog,
      builder: (c, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Padding(padding: EdgeInsets.all(12), child: Center(child: CircularProgressIndicator()));
        }
        final all = snap.data ?? const <CatalogEntry>[];
        if (snap.hasError || all.isEmpty) {
          return Column(children: [
            const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: Text('لا توجد مقاييس منشورة بعد. يجب أن يسجّل الأستاذ أولاً (بريد جامعي)، ويؤكد بريده، ويُنشئ مقياسه ويضيف الطلبة ثم يضغط مزامنة. بعدها ترجع هنا وتختار.',
                  style: TextStyle(color: AppColors.muted)),
            ),
            _dd('التخصص', null, const [], null),
            _dd('السنة', null, const [], null),
            _dd('المقياس', null, const [], null),
            _dd('الفوج', null, const [], null),
          ]);
        }
        final specs = {for (final e in all) e.specialty}.toList()..sort();
        final years = [for (final y in kYears) if (all.any((e) => e.specialty == specialty && e.year == y)) y];
        final mods = [for (final e in all) if (e.specialty == specialty && e.year == year) e];
        final sel = mods.where((e) => e.id == moduleId).toList();
        final groups = sel.isEmpty ? <String>[] : sel.first.groups;
        return Column(children: [
          _dd('التخصص', specialty, [for (final s in specs) (s, s)], (v) => setState(() {
                specialty = v;
                year = moduleId = group = null;
              })),
          _dd('السنة', year, [for (final y in years) (y, y)], (v) => setState(() {
                year = v;
                moduleId = group = null;
              })),
          _dd('المقياس', moduleId, [for (final m in mods) (m.id, m.module)], (v) => setState(() {
                moduleId = v;
                group = null;
              })),
          _dd('الفوج', group, [for (final g in groups) (g, g)], (v) => setState(() => group = v)),
        ]);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Center(child: Image.asset('assets/logo.png', height: 170)),
                const SizedBox(height: 4),
                const Text('نظام المتابعة البيداغوجية وإدارة الحضور والتقييمات',
                    textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted)),
                const SizedBox(height: 22),
                SegmentedButton<bool>(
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
                const SizedBox(height: 18),
                Text(signup ? 'إنشاء حساب ${teacher ? 'أستاذ' : 'طالب'}' : 'تسجيل الدخول',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                const SizedBox(height: 12),
                if (signup) ...[
                  _field(first, 'الاسم'),
                  _field(last, 'اللقب'),
                ],
                _field(email, teacher ? 'البريد الجامعي' : 'البريد الإلكتروني', type: TextInputType.emailAddress, ltr: true),
                if (signup && !teacher) ...[
                  _field(bac, 'رقم تسجيل البكالوريا', ltr: true),
                  _catalogPickers(),
                ],
                _field(pass, 'كلمة السر',
                    ltr: true,
                    obscure: hide,
                    suffix: IconButton(
                      icon: Icon(hide ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                      onPressed: () => setState(() => hide = !hide),
                    )),
                if (signup && teacher)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 10),
                    child: Text('سنرسل رابط تأكيد إلى بريدك الجامعي. لا يمكن استعمال الحساب قبل التأكيد.',
                        style: TextStyle(color: AppColors.muted, fontSize: 13)),
                  ),
                if (signup && !teacher)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 10),
                    child: Text('سنرسل رابط تأكيد إلى بريدك. رقم التسجيل يربط حسابك بنتائجك في كل مقياس.',
                        style: TextStyle(color: AppColors.muted, fontSize: 13)),
                  ),
                if (error != null)
                  Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(error!, style: const TextStyle(color: AppColors.bad))),
                if (info != null)
                  Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(info!, style: const TextStyle(color: AppColors.good))),
                FilledButton(
                  onPressed: busy ? null : _submit,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(busy ? '...' : (signup ? 'إنشاء الحساب' : 'دخول')),
                  ),
                ),
                if (!signup)
                  TextButton(onPressed: busy ? null : _forgot, child: const Text('نسيت كلمة السر؟')),
                TextButton(
                  onPressed: busy
                      ? null
                      : () => setState(() {
                            signup = !signup;
                            error = null;
                            info = null;
                          }),
                  child: Text(signup ? 'لدي حساب بالفعل' : 'إنشاء حساب جديد'),
                ),
              ]),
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
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Icon(Icons.mark_email_unread_outlined, size: 56, color: Brand.teal),
                const SizedBox(height: 14),
                const Text('أكّد بريدك الإلكتروني',
                    textAlign: TextAlign.center, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(widget.email, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted)),
                ),
                const SizedBox(height: 8),
                const Text('أرسلنا رابط التأكيد. افتحه ثم عد إلى هنا واضغط الزر.',
                    textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted)),
                if (msg != null)
                  Padding(padding: const EdgeInsets.only(top: 12), child: Text(msg!, textAlign: TextAlign.center)),
                const SizedBox(height: 18),
                FilledButton(onPressed: busy ? null : _check, child: Text(busy ? '...' : 'لقد أكدت بريدي')),
                TextButton(onPressed: _resend, child: const Text('أعد إرسال الرابط')),
                TextButton(onPressed: widget.service.signOut, child: const Text('تسجيل الخروج')),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
