import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:material_ui/material_ui.dart';

import 'admin_store.dart';
import 'auth_service.dart';
import 'brand.dart';
import 'firebase_options_admin.dart';
import 'screens/admin.dart';
import 'screens/admin_login.dart';
import 'screens/login.dart';
import 'theme.dart';
import 'update_check.dart';

/// The manager's companion app. Same backend as الرفيق, but it opens on the
/// platform admin's account only: sign in, confirm the mailbox, then the
/// admin area. Teacher and student work stays in the main app.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: firebaseOptionsAdmin);
  // The manager's app follows the same light/dark choice as the rest of the
  // platform, so a jury member who switches the phone to dark does not get a
  // white app in the middle of the demo.
  await loadDarkMode();
  darkMode.addListener(() => WidgetsBinding.instance.addPostFrameCallback((_) => rebuildAll()));
  // Its own build pointer, so the two apps update apart.
  updateFetcher = () async {
    final d = await FirebaseFirestore.instance.collection('app').doc('latestAdmin').get();
    return d.data();
  };
  runApp(const AdminApp());
}

class AdminApp extends StatelessWidget {
  const AdminApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'الرفيق - المدير',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (c, child) => Directionality(textDirection: TextDirection.rtl, child: child!),
      home: const UpdateWatcher(child: AdminGate()),
    );
  }
}

/// Login → mailbox confirmed → the admin area. Any other account is told that
/// this app belongs to the platform manager and sent back out.
class AdminGate extends StatefulWidget {
  const AdminGate({super.key});

  @override
  State<AdminGate> createState() => _AdminGateState();
}

class _AdminGateState extends State<AdminGate> {
  final service = AuthService();

  Widget _waiting() => const Scaffold(body: Center(child: CircularProgressIndicator()));

  Widget _notice(String text) => Scaffold(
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
                  Text(text, textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted, height: 1.7)),
                  const SizedBox(height: 18),
                  TextButton(onPressed: service.signOut, child: const Text('تسجيل الخروج')),
                ]),
              ),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: service.auth.userChanges(),
      builder: (c, snap) {
        if (snap.connectionState == ConnectionState.waiting) return _waiting();
        final user = snap.data;
        if (user == null) return AdminLoginScreen(service: service);
        return StreamBuilder<Account?>(
          key: ValueKey(user.uid),
          stream: service.accountStream(user.uid),
          builder: (c, acc) {
            final a = acc.data;
            if (acc.hasError) {
              return _notice('تعذر قراءة الحساب. تحقق من الاتصال ثم أعد المحاولة.');
            }
            if (acc.connectionState == ConnectionState.waiting) return _waiting();
            if (a == null || a.role.isEmpty) {
              return _notice('هذا الحساب ليس له ملف على المنصة. سجّل الخروج، وأنشئ حسابك من تطبيق الرفيق.');
            }
            if (!user.emailVerified) {
              return VerifyEmailScreen(service: service, email: user.email ?? '');
            }
            if (a.suspended) return SuspendedScreen(service: service, account: a);
            if (!a.isAdmin) {
              return _notice('هذا التطبيق مخصص لحساب مدير المنصة. حسابك أستاذ أو طالب، فاستعمل تطبيق الرفيق.');
            }
            return AdminShell(store: FirestoreAdminStore(user.uid), service: service, account: a);
          },
        );
      },
    );
  }
}
