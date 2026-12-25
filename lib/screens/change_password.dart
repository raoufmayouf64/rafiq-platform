import 'package:material_ui/material_ui.dart';

import '../design_system.dart';
import '../failure_text.dart';

/// What to tell a person when a password change failed.
///
/// The reasons are told apart where the server names them: a wrong current
/// password, a password the server refuses as too weak, a session too old to
/// change it, and a server that is simply unreachable. Anything else says so
/// plainly instead of guessing.
String passwordErrorText(Object e) {
  final low = e.toString().toLowerCase();
  bool has(List<String> needles) => needles.any(low.contains);

  if (has(const [
    'wrong-password',
    'invalid-credential',
    'invalid-login-credentials',
    'invalid password',
    'email and password',
  ])) {
    return 'كلمة السر الحالية غير صحيحة. تحقق منها وأعد المحاولة.';
  }
  if (has(const ['weak-password', 'password should be', 'at least 6 characters'])) {
    return 'كلمة السر الجديدة ضعيفة. اختر كلمة أطول.';
  }
  if (has(const ['requires-recent-login', 'recent login', 'session has expired'])) {
    return 'لأسباب أمنية، سجّل الخروج ثم ادخل من جديد وأعد المحاولة.';
  }
  if (has(const ['too-many-requests', 'too many attempts'])) {
    return 'محاولات كثيرة في وقت قصير. انتظر قليلا ثم أعد المحاولة.';
  }
  if (has(const ['no-session', 'no-email'])) {
    return 'انتهت الجلسة. سجّل الخروج ثم ادخل من جديد.';
  }
  return failureText(e, what: 'تعذر تغيير كلمة السر');
}

/// The check the screen runs before it calls the server, so an obvious mistake
/// costs nothing and the person is told which field is wrong.
///
/// Returns the message for the first problem, or null when the three fields
/// are ready to send.
String? passwordProblem({
  required String current,
  required String next,
  required String confirm,
  int minLength = 6,
}) {
  if (current.isEmpty) return 'أدخل كلمة السر الحالية.';
  if (next.length < minLength) return 'كلمة السر الجديدة لازم تكون $minLength أحرف على الأقل.';
  if (next == current) return 'كلمة السر الجديدة لازم تكون مختلفة على الحالية.';
  if (confirm != next) return 'التأكيد ما يطابقش كلمة السر الجديدة.';
  return null;
}

/// Changes the signed-in account's password from inside the app, for a student
/// and a teacher alike: the same three fields, the same rules.
///
/// The change itself is taken as a function rather than as the whole service,
/// so a test drives the screen without a session. In the app it is the one call
/// the service already made: re-enter with the current password, then set the
/// new one.
class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key, required this.change, this.minLength = 6});

  final Future<void> Function(String current, String next) change;
  final int minLength;

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();
  bool _hideCurrent = true;
  bool _hideNext = true;
  bool _hideConfirm = true;
  bool _busy = false;
  String? _error;
  String? _done;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final problem = passwordProblem(
      current: _current.text,
      next: _next.text,
      confirm: _confirm.text,
      minLength: widget.minLength,
    );
    if (problem != null) {
      setState(() {
        _error = problem;
        _done = null;
      });
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _done = null;
    });
    try {
      await widget.change(_current.text, _next.text);
      if (!mounted) return;
      _current.clear();
      _next.clear();
      _confirm.clear();
      setState(() {
        _busy = false;
        _done = 'تم تغيير كلمة السر. استعملها في المرة الجاية اللي تدخل بيها.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = passwordErrorText(e);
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

  /// A line that says what happened: red for a refusal, green for a change that
  /// went through.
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
    return DsPage(
      title: 'تغيير كلمة السر',
      child: DsCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const DsHead(
            icon: Icons.lock_outline,
            title: 'كلمة السر',
            subtitle: 'اكتب كلمة السر الحالية، ثم الجديدة مرتين.',
          ),
          const SizedBox(height: 18),
          _field(
            _current,
            'كلمة السر الحالية',
            hide: _hideCurrent,
            onToggle: () => setState(() => _hideCurrent = !_hideCurrent),
          ),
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
          if (_error != null) _note(_error!, Icons.error_outline, Ds.bad),
          if (_done != null) _note(_done!, Icons.check_circle_outline, Ds.good),
          DsPrimary(
            label: 'تغيير كلمة السر',
            busy: _busy,
            icon: Icons.lock_reset,
            onPressed: _busy ? null : _submit,
          ),
        ]),
      ),
    );
  }
}
