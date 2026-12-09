import 'package:material_ui/material_ui.dart';

import '../auth_service.dart';
import '../brand.dart';
import '../theme.dart';

/// A teacher who signed up and waits for an admin. Nothing of his works yet.
class PendingApprovalScreen extends StatelessWidget {
  final AuthService service;
  final Account account;
  const PendingApprovalScreen({super.key, required this.service, required this.account});

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.surface,
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const Icon(Icons.hourglass_top_outlined, size: 56, color: Brand.teal),
                  const SizedBox(height: 14),
                  const Text('بانتظار موافقة الإدارة',
                      textAlign: TextAlign.center, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 10),
                  Text(
                    'حسابك أُنشئ، لكنه يحتاج موافقة إدارة المنصة قبل أن يُفتح. ستُفتح تلقائياً بعد الموافقة.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.muted, height: 1.6),
                  ),
                  const SizedBox(height: 8),
                  Text(account.name, textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted, fontSize: 13)),
                  const SizedBox(height: 20),
                  TextButton(onPressed: service.signOut, child: const Text('تسجيل الخروج')),
                ]),
              ),
            ),
          ),
        ),
      );
}

/// A suspended account: it keeps its data but cannot be used.
class SuspendedScreen extends StatelessWidget {
  final AuthService service;
  final Account account;
  const SuspendedScreen({super.key, required this.service, required this.account});

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.surface,
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Icon(Icons.block_outlined, size: 56, color: AppColors.bad),
                  const SizedBox(height: 14),
                  const Text('الحساب موقوف',
                      textAlign: TextAlign.center, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 10),
                  Text('أوقف مدير المنصة هذا الحساب. بياناتك محفوظة، ولا يمكن استعمال الحساب حتى يُعاد تفعيله.',
                      textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted, height: 1.6)),
                  const SizedBox(height: 20),
                  TextButton(onPressed: service.signOut, child: const Text('تسجيل الخروج')),
                ]),
              ),
            ),
          ),
        ),
      );
}

/// Shown in the main app when the signed-in account is the platform manager:
/// the admin area lives in the separate manager app, not here.
class ManagerAccountNotice extends StatelessWidget {
  final AuthService service;
  const ManagerAccountNotice({super.key, required this.service});

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.surface,
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const Icon(Icons.admin_panel_settings_outlined, size: 56, color: Brand.teal),
                  const SizedBox(height: 14),
                  const Text('هذا حساب مدير المنصة',
                      textAlign: TextAlign.center, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 10),
                  Text('لوحة الإدارة في تطبيق «الرفيق - المدير» المستقل. افتحه لتوافق على الأساتذة وتدير المنصة.',
                      textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted, height: 1.7)),
                  const SizedBox(height: 20),
                  TextButton(onPressed: service.signOut, child: const Text('تسجيل الخروج')),
                ]),
              ),
            ),
          ),
        ),
      );
}
