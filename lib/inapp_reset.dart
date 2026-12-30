import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'design_system.dart';
import 'failure_text.dart';

/// The reset link Firebase puts in the email, read as the two values the app
/// needs: the one-time code and what the link is for.
class ResetLink {
  const ResetLink(this.code, this.mode);

  final String code;
  final String mode;

  static ResetLink? parse(String? url) {
    if (url == null || url.isEmpty) return null;
    var uri = Uri.tryParse(url);
    if (uri == null) return null;
    // The link Firebase emails when the app handles the action is a Hosting
    // link that carries the action URL inside its own `link` parameter, percent
    // encoded; the code is on that inner URL, not on the outer one.
    final wrapped = uri.queryParameters['link'];
    if (wrapped != null && wrapped.isNotEmpty) {
      final inner = Uri.tryParse(wrapped);
      if (inner != null) uri = inner;
    }
    final code = uri.queryParameters['oobCode'] ?? '';
    final mode = uri.queryParameters['mode'] ?? '';
    if (code.isEmpty) return null;
    if (mode.isNotEmpty && mode != 'resetPassword') return null;
    return ResetLink(code, mode.isEmpty ? 'resetPassword' : mode);
  }
}

/// The bridge to MainActivity, which receives the App Link and hands it over.
const MethodChannel resetLinks = MethodChannel('rafiq/links');

/// The link the app was started with, or null when it was started normally.
Future<String?> initialResetLink() async {
  try {
    return await resetLinks.invokeMethod<String>('initialLink');
  } on PlatformException {
    return null;
  } on MissingPluginException {
    return null;
  }
}

/// A link that arrived while the app was already running.
void listenForResetLinks(void Function(String url) onLink) {
  resetLinks.setMethodCallHandler((call) async {
    if (call.method == 'link') {
      final url = call.arguments;
      if (url is String && url.isNotEmpty) onLink(url);
    }
    return null;
  });
}

/// What to tell a person when the reset itself failed.
/// The Firebase code behind a failure, when there is one. It is the one piece
/// of information that makes a screenshot diagnosable, so the screen shows it.
String? resetErrorCode(Object e) {
  if (e is FirebaseAuthException) return e.code;
  final m = RegExp(r'(?:firebase_auth/|auth/)([a-z0-9-]+)').firstMatch(e.toString().toLowerCase());
  return m?.group(1);
}

String resetErrorText(Object e) {
  final low = e.toString().toLowerCase();
  bool has(List<String> needles) => needles.any(low.contains);

  if (has(const ['expired-action-code', 'expired action code'])) {
    return 'انتهت صلاحية الرابط. اطلب رابطاً جديداً من شاشة الدخول: «نسيت كلمة السر؟».';
  }
  if (has(const ['invalid-action-code', 'invalid action code'])) {
    return 'هذا الرابط غير صالح أو استُعمل من قبل. اطلب رابطاً جديداً.';
  }
  if (has(const ['weak-password', 'password should be', 'at least 6 characters'])) {
    return 'كلمة السر الجديدة ضعيفة. اختر كلمة أطول.';
  }
  if (has(const ['password-does-not-meet-requirements', 'does not meet requirements'])) {
    return 'كلمة السر لا تحقق شروط الحساب. جرّب كلمة أطول فيها حروف وأرقام.';
  }
  if (has(const ['user-not-found'])) {
    return 'لا يوجد حساب بهذا البريد. تحقق من البريد أو أنشئ حساباً جديداً.';
  }
  if (has(const ['user-disabled'])) {
    return 'هذا الحساب موقوف. راجع إدارة المنصة.';
  }
  if (has(const ['internal-error', 'temporarily unavailable'])) {
    return 'خلل مؤقت عند الخادم. أعد المحاولة بعد قليل.';
  }
  if (has(const ['invalid-email'])) {
    return 'البريد المرتبط بالرابط غير صالح.';
  }
  if (has(const ['too-many-requests', 'too many attempts'])) {
    return 'محاولات كثيرة في وقت قصير. انتظر قليلا ثم أعد المحاولة.';
  }
  if (has(const ['network-request-failed', 'network error', 'unreachable'])) {
    return 'تعذر الاتصال. تحقق من الإنترنت ثم أعد المحاولة.';
  }
  return failureText(e, what: 'تعذر تعيين كلمة السر');
}

bool _isDeadCode(String? code) =>
    code == 'expired-action-code' || code == 'invalid-action-code';

/// Sets a forgotten password from the link the person received: the app reads
/// the code out of the link, confirms the address it belongs to, then asks for
/// the new password twice.
///
/// The two server calls are taken as functions so a test drives the screen
/// without a session or a real link; in the app they are the Firebase calls.
class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({
    super.key,
    required this.oobCode,
    this.verify,
    this.confirm,
    this.minLength = 6,
  });

  final String oobCode;
  final Future<String> Function(String code)? verify;
  final Future<void> Function(String code, String password)? confirm;
  final int minLength;

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final _next = TextEditingController();
  final _confirm = TextEditingController();
  bool _hideNext = true;
  bool _hideConfirm = true;
  bool _checking = true;
  bool _busy = false;
  /// Set when the link itself is dead (expired or already used): the fields go
  /// away, because retyping a password cannot fix a dead link.
  bool _dead = false;
  String _email = '';
  String? _error;
  String? _done;

  @override
  void initState() {
    super.initState();
    _check();
  }

  @override
  void dispose() {
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    try {
      final email = await (widget.verify ?? FirebaseAuth.instance.verifyPasswordResetCode)(widget.oobCode);
      if (!mounted) return;
      setState(() {
        _checking = false;
        _email = email;
      });
    } catch (e) {
      debugPrint('reset link check failed: $e');
      if (!mounted) return;
      final code = resetErrorCode(e);
      setState(() {
        _checking = false;
        _dead = _isDeadCode(code);
        _error = code == null ? resetErrorText(e) : '${resetErrorText(e)}\n($code)';
      });
    }
  }

  Future<void> _submit() async {
    if (_busy || _checking || _done != null) return;
    final next = _next.text;
    if (next.length < widget.minLength) {
      setState(() => _error = 'كلمة السر الجديدة لازم تكون ${widget.minLength} أحرف على الأقل.');
      return;
    }
    if (_confirm.text != next) {
      setState(() => _error = 'التأكيد ما يطابقش كلمة السر الجديدة.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final injected = widget.confirm;
      if (injected != null) {
        await injected(widget.oobCode, next);
      } else {
        // confirmPasswordReset takes named parameters; passing them positionally
        // is a call the runtime refuses, which is what this screen used to do.
        await FirebaseAuth.instance.confirmPasswordReset(code: widget.oobCode, newPassword: next);
      }
      if (!mounted) return;
      _next.clear();
      _confirm.clear();
      setState(() {
        _busy = false;
        _done = 'تم تعيين كلمة السر. ادخل بها الآن من شاشة الدخول.';
      });
    } catch (e) {
      debugPrint('reset password failed: $e');
      if (!mounted) return;
      final code = resetErrorCode(e);
      setState(() {
        _busy = false;
        _dead = _isDeadCode(code);
        _error = code == null ? resetErrorText(e) : '${resetErrorText(e)}\n($code)';
      });
    }
  }

  Widget _field(
    TextEditingController c,
    String label, {
    required bool hide,
    required VoidCallback onToggle,
    String? helper,
  }) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: c,
          obscureText: hide,
          autocorrect: false,
          enableSuggestions: false,
          textDirection: TextDirection.ltr,
          textAlign: TextAlign.left,
          decoration: InputDecoration(
            labelText: label,
            helperText: helper,
            suffixIcon: IconButton(
              tooltip: hide ? 'إظهار' : 'إخفاء',
              icon: Icon(hide ? Icons.visibility_outlined : Icons.visibility_off_outlined),
              onPressed: onToggle,
            ),
          ),
        ),
      );

  Widget _note(String text, IconData icon, Color tone) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: tone.withValues(alpha: 0.10),
          borderRadius: const BorderRadius.all(Ds.rField),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 18, color: tone),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(fontFamily: Ds.fontFamily, color: tone, fontSize: 12.5, height: 1.5),
            ),
          ),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final blocked = _done != null || _dead || (_error != null && _email.isEmpty && !_checking);
    return DsPage(
      title: 'تعيين كلمة السر',
      child: DsCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const DsHead(
            icon: Icons.lock_reset,
            title: 'كلمة سر جديدة',
            subtitle: 'هذه الصفحة تفتح من رابط الاستعادة الذي وصلك بالبريد.',
          ),
          const SizedBox(height: 18),
          if (_checking)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text('نتحقق من الرابط…', style: Ds.text),
            ),
          if (_email.isNotEmpty && _done == null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text('الحساب: $_email', style: Ds.text),
            ),
          if (!blocked && !_checking) ...[
            _field(
              _next,
              'كلمة السر الجديدة',
              hide: _hideNext,
              helper: '${widget.minLength} أحرف على الأقل',
              onToggle: () => setState(() => _hideNext = !_hideNext),
            ),
            _field(
              _confirm,
              'تأكيد كلمة السر الجديدة',
              hide: _hideConfirm,
              onToggle: () => setState(() => _hideConfirm = !_hideConfirm),
            ),
          ],
          if (_error != null) _note(_error!, Icons.error_outline, Ds.bad),
          if (_done != null) _note(_done!, Icons.check_circle_outline, Ds.good),
          if (!blocked && !_checking)
            DsPrimary(
              label: 'تعيين كلمة السر',
              busy: _busy,
              icon: Icons.check,
              onPressed: _busy ? null : _submit,
            ),
          if (blocked)
            DsGhost(
              label: 'العودة إلى الدخول',
              onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
            ),
        ]),
      ),
    );
  }
}
