import 'package:material_ui/material_ui.dart';

import '../theme.dart';

class LoginScreen extends StatelessWidget {
  final Future<void> Function() onGoogle;
  final String? error;
  final bool busy;
  const LoginScreen({super.key, required this.onGoogle, this.error, this.busy = false});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Container(
                  width: 64,
                  height: 64,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(16)),
                  child: const Icon(Icons.school_outlined, color: Colors.white, size: 34),
                ),
                const SizedBox(height: 20),
                const Text('منصة الرفيق', textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                const Text('نظام المتابعة البيداغوجية وإدارة الحضور والتقييمات',
                    textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted)),
                const SizedBox(height: 32),
                FilledButton.icon(
                  onPressed: busy ? null : onGoogle,
                  icon: const Icon(Icons.login),
                  label: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(busy ? '...' : 'الدخول بحساب Google'),
                  ),
                ),
                const SizedBox(height: 10),
                const Text('الأستاذ والطالب يدخلان من هنا، ثم يختاران صفتهما.',
                    textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted, fontSize: 13)),
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: Text(error!, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.bad)),
                  ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class RolePicker extends StatelessWidget {
  final void Function(String) onPick;
  final VoidCallback onSignOut;
  const RolePicker({super.key, required this.onPick, required this.onSignOut});

  @override
  Widget build(BuildContext context) {
    Widget card(String role, IconData icon, String title, String sub) => InkWell(
          onTap: () => onPick(role),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(children: [
              Icon(icon, color: AppColors.primary, size: 30),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                  Text(sub, style: const TextStyle(color: AppColors.muted)),
                ]),
              ),
            ]),
          ),
        );
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Text('كيف تريد المتابعة؟', textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                const SizedBox(height: 20),
                card('teacher', Icons.badge_outlined, 'أستاذ', 'إدارة الطلبة والحضور والنقاط'),
                const SizedBox(height: 12),
                card('student', Icons.person_outline, 'طالب', 'عرض حضوري ونقاطي'),
                const SizedBox(height: 20),
                TextButton(onPressed: onSignOut, child: const Text('تسجيل الخروج')),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
