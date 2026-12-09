import 'package:material_ui/material_ui.dart';

import '../auth_service.dart';
import '../update_check.dart';
import 'admin_ui.dart';

/// The manager app's sign-in. Teal header, the logo, then the two fields.
/// No role choice and no sign-up: the account decides everything, and an
/// admin account is made by hand in the console.
class AdminLoginScreen extends StatefulWidget {
  final AuthService service;
  const AdminLoginScreen({super.key, required this.service});

  @override
  State<AdminLoginScreen> createState() => _AdminLoginScreenState();
}

class _AdminLoginScreenState extends State<AdminLoginScreen> {
  bool busy = false;
  bool hide = true;
  String? error;
  String? info;
  final email = TextEditingController();
  final pass = TextEditingController();

  @override
  void dispose() {
    email.dispose();
    pass.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!isValidEmail(email.text)) {
      setState(() {
        error = 'أدخل بريداً إلكترونياً صحيحاً.';
        info = null;
      });
      return;
    }
    if (pass.text.isEmpty) {
      setState(() {
        error = 'أدخل كلمة السر.';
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
      await widget.service.signIn(email.text, pass.text);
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

  Widget _field(TextEditingController c, String hint, {bool obscure = false, bool ltr = false}) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextField(
          controller: c,
          obscureText: obscure,
          autocorrect: false,
          enableSuggestions: !obscure && !ltr,
          keyboardType: ltr ? TextInputType.emailAddress : TextInputType.text,
          textDirection: ltr ? TextDirection.ltr : null,
          textAlign: ltr ? TextAlign.left : TextAlign.start,
          style: const TextStyle(fontSize: 14, color: AdminColors.text),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(color: Color(0xFF94A3B8), fontSize: 13.5),
            filled: true,
            fillColor: AdminColors.field,
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            suffixIcon: obscure
                ? IconButton(
                    icon: Icon(hide ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                        size: 20, color: AdminColors.muted),
                    onPressed: () => setState(() => hide = !hide),
                  )
                : null,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: AdminColors.primary, width: 1.2),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AdminColors.bg,
      body: SingleChildScrollView(
        child: Column(children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(22, 62, 22, 30),
            decoration: const BoxDecoration(
              gradient: AdminColors.gradient,
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(34)),
            ),
            child: Column(children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                child: Image.asset('assets/logo.png', height: 62),
              ),
              const SizedBox(height: 14),
              const Text('الرفيق',
                  style: TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800, letterSpacing: 0.4)),
              const SizedBox(height: 6),
              const Text('لوحة إدارة المنصة',
                  style: TextStyle(color: Color(0xD9FFFFFF), fontSize: 14, fontWeight: FontWeight.w600)),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 20, 18, 24),
            child: AdminCard(
              padding: const EdgeInsets.all(18),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Text('تسجيل الدخول',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: AdminColors.text)),
                const SizedBox(height: 4),
                const Text('ببريد المدير وكلمة السر',
                    style: TextStyle(fontSize: 12.5, color: AdminColors.muted)),
                const SizedBox(height: 16),
                _field(email, 'البريد الإلكتروني', ltr: true),
                _field(pass, 'كلمة السر', obscure: true, ltr: true),
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4, bottom: 6),
                    child: Text(error!, style: const TextStyle(color: AdminColors.red, fontSize: 12.5)),
                  ),
                if (info != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4, bottom: 6),
                    child: Text(info!, style: const TextStyle(color: AdminColors.green, fontSize: 12.5)),
                  ),
                const SizedBox(height: 8),
                AdminPrimaryButton(label: busy ? '...' : 'دخول', icon: Icons.login, onPressed: busy ? null : _submit),
                TextButton(
                  onPressed: busy ? null : _forgot,
                  child: const Text('نسيت كلمة السر؟', style: TextStyle(color: AdminColors.primary, fontSize: 13)),
                ),
              ]),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 14),
            child: Column(children: [
              const Text('حساب الأستاذ والطالب في تطبيق «الرفيق».',
                  textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: AdminColors.muted)),
              const SizedBox(height: 8),
              Text('الإصدار $kVersionName',
                  style: const TextStyle(fontSize: 11.5, color: Color(0xFF94A3B8))),
            ]),
          ),
        ]),
      ),
    );
  }
}
