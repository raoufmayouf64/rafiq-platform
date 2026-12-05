import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'app_state.dart';
import 'auth_service.dart';
import 'firebase_options.dart';
import 'screens/login.dart';
import 'screens/portal.dart';
import 'screens/shell.dart';
import 'screens/splash.dart';
import 'store.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: firebaseOptions);
  runApp(const RafiqApp());
}

class RafiqApp extends StatelessWidget {
  const RafiqApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Alrafiq',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (c, child) => Directionality(textDirection: TextDirection.rtl, child: child!),
      home: const SplashGate(child: AuthGate()),
    );
  }
}

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});
  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  final service = AuthService();

  Widget _waiting({bool signOut = false}) => Scaffold(
        body: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const CircularProgressIndicator(),
            if (signOut) TextButton(onPressed: service.signOut, child: const Text('تسجيل الخروج')),
          ]),
        ),
      );

  Widget _notice(String text) => Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(text, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton(onPressed: service.signOut, child: const Text('تسجيل الخروج')),
            ]),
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
        if (user == null) return AuthScreen(service: service);
        return StreamBuilder<Account?>(
          key: ValueKey(user.uid),
          stream: service.accountStream(user.uid),
          builder: (c, acc) {
            final a = acc.data;
            if (acc.hasError) return _notice('تعذر قراءة الحساب. تحقق من الاتصال ثم أعد المحاولة.');
            if (a == null || a.role.isEmpty) return _waiting(signOut: true);
            if (!user.emailVerified) {
              return VerifyEmailScreen(service: service, email: user.email ?? '');
            }
            if (a.isStudent) {
              return StudentPortalScreen(
                source: FirestorePortalSource(),
                onSignOut: service.signOut,
                regNo: a.bac,
                tid: a.tid,
              );
            }
            if (!(user.email ?? '').toLowerCase().endsWith('.dz')) {
              return _notice('حساب الأستاذ يتطلب بريداً جامعياً ينتهي بـ .dz');
            }
            return ChangeNotifierProvider(
              key: ValueKey(user.uid),
              create: (_) => AppState(FirestoreStore(user.uid)),
              child: TeacherShell(onSignOut: service.signOut, email: user.email),
            );
          },
        );
      },
    );
  }
}
