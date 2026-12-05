import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_state.dart';
import 'firebase_options.dart';
import 'screens/login.dart';
import 'screens/portal.dart';
import 'screens/shell.dart';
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
      title: 'منصة الرفيق',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (c, child) => Directionality(textDirection: TextDirection.rtl, child: child!),
      home: const AuthGate(),
    );
  }
}

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});
  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  String? role;
  bool roleLoaded = false;
  bool busy = false;
  String? error;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (mounted) {
        setState(() {
          role = p.getString('role');
          roleLoaded = true;
        });
      }
    });
  }

  Future<void> _google() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await FirebaseAuth.instance.signInWithProvider(GoogleAuthProvider());
    } on FirebaseAuthException catch (e) {
      setState(() => error = 'تعذر تسجيل الدخول (${e.code}). حاول مرة أخرى.');
    } catch (e) {
      setState(() => error = 'تعذر تسجيل الدخول: $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _setRole(String? r) async {
    final p = await SharedPreferences.getInstance();
    if (r == null) {
      await p.remove('role');
    } else {
      await p.setString('role', r);
    }
    if (mounted) setState(() => role = r);
  }

  Future<void> _signOut() async {
    await _setRole(null);
    await FirebaseAuth.instance.signOut();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (c, snap) {
        if (snap.connectionState == ConnectionState.waiting || !roleLoaded) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        final user = snap.data;
        if (user == null) return LoginScreen(onGoogle: _google, error: error, busy: busy);
        if (role == null) return RolePicker(onPick: _setRole, onSignOut: _signOut);
        if (role == 'student') {
          return StudentPortalScreen(source: FirestorePortalSource(), onSignOut: _signOut);
        }
        return ChangeNotifierProvider(
          key: ValueKey(user.uid),
          create: (_) => AppState(FirestoreStore(user.uid)),
          child: TeacherShell(onSignOut: _signOut, email: user.email),
        );
      },
    );
  }
}
