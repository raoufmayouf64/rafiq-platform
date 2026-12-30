import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'app_state.dart';
import 'auth_service.dart';
import 'data/backend.dart';
import 'data/sb.dart';
import 'data/supabase_portal.dart';
import 'firebase_options.dart';
import 'inapp_reset.dart';
import 'screens/account_state.dart';
import 'screens/login.dart';
import 'screens/manager.dart';
import 'screens/verify_card.dart';
import 'screens/onboarding.dart';
import 'push.dart';
import 'screens/portal.dart';
import 'screens/shell.dart';
import 'screens/splash.dart';
import 'theme.dart';
import 'update_check.dart';
import 'widgets.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: firebaseOptions);
  // The emails Firebase sends (password reset, address verification, address
  // change) and the page their links open both follow this language code. One
  // line here is what makes them Arabic instead of English; without it every
  // one of those links is in English whatever the app's own language is.
  if (!kUseSupabase) await FirebaseAuth.instance.setLanguageCode('ar');
  // A password-reset link opens the app; take the code before the first frame
  // and open the screen once the navigator exists.
  if (!kUseSupabase) {
    pendingResetLink = ResetLink.parse(await initialResetLink());
    listenForResetLinks((url) {
      final link = ResetLink.parse(url);
      if (link != null) openResetLink(link);
    });
  }
  if (kUseSupabase) await initSupabase();
  await loadDarkMode();
  darkMode.addListener(() => WidgetsBinding.instance.addPostFrameCallback((_) => rebuildAll()));
  runApp(const RafiqApp());
  WidgetsBinding.instance.addPostFrameCallback((_) {
    final link = pendingResetLink;
    if (link != null) openResetLink(link);
  });
}

/// The navigator the app's own screens are pushed onto, so a link that arrives
/// from outside can open a screen whatever is showing.
final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

/// A reset link waiting for the navigator: set on a cold start, consumed by the
/// first frame.
ResetLink? pendingResetLink;

void openResetLink(ResetLink link, {bool retried = false}) {
  final nav = appNavigatorKey.currentState;
  if (nav == null) {
    pendingResetLink = link;
    // The navigator is built on the first frame; try once more after it, so a
    // link that arrives before then is not lost.
    if (!retried) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final again = pendingResetLink;
        if (again != null) openResetLink(again, retried: true);
      });
    }
    return;
  }
  pendingResetLink = null;
  nav.push(MaterialPageRoute(builder: (_) => ResetPasswordScreen(oobCode: link.code)));
}

class RafiqApp extends StatelessWidget {
  const RafiqApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: darkMode,
      builder: (context, dark, _) => MaterialApp(
      title: 'Alrafiq',
      navigatorKey: appNavigatorKey,
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      scaffoldMessengerKey: pushMessenger,
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (c, child) => Directionality(textDirection: TextDirection.rtl, child: child!),
      home: UpdateWatcher(child: SplashGate(child: OnboardingGate(signedIn: () => signedInNow, child: const AuthGate()))),
    ));
  }
}

/// The signed-in person's mailbox, whichever backend holds the session.
String emailOf(SignedIn u) =>
    kUseSupabase ? (sbUser?.email ?? '') : (FirebaseAuth.instance.currentUser?.email ?? '');

String accountCacheKey(String uid) => '${kUseSupabase ? 'supabase' : 'firebase'}:$uid';

enum ProfileGate { loading, missing, ok }

/// Decides what to show while the profile (accounts/{uid}) loads. A brand-new
/// account gets a short grace period because the profile is written just after
/// the sign-up call returns. After that a missing profile is a real problem
/// (for example a session left over from the first version), so say so
/// instead of spinning forever.
ProfileGate profileGate({required bool loading, required bool hasProfile, Duration? accountAge}) {
  if (hasProfile) return ProfileGate.ok;
  if (loading) return ProfileGate.loading;
  if (accountAge != null && accountAge < const Duration(seconds: 45)) return ProfileGate.loading;
  return ProfileGate.missing;
}

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});
  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  final service = newAuthService();
  StreamSubscription<SignedIn?>? _sub;
  SignedIn? _user;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _sub = service.sessionStream().listen(_onSession);
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  /// Every new session passes the role guard before any screen opens. The login
  /// screen is still mounted at that moment, so a refusal is a line he reads
  /// there instead of a screen that flashes and comes back empty.
  Future<void> _onSession(SignedIn? u) async {
    if (u == null) {
      if (mounted) setState(() { _user = null; _ready = true; });
      return;
    }
    final intent = pendingSignIn.value;
    if (intent == null) {
      if (mounted) setState(() { _user = u; _ready = true; });
      return;
    }
    String refusal = '';
    try {
      final acc = await service.currentAccount();
      if (acc != null) {
        // The role is the account's, never the screen's. Only the teacher
        // domain rule can still refuse here.
        refusal = signInRefusal(teacher: acc.isTeacher, email: intent.email, role: acc.role);
      }
    } catch (_) {
      // The account could not be read; the gate below says that in its own line
      // rather than turning him away for a reason it does not know.
    }
    pendingSignIn.value = null;
    if (refusal.isNotEmpty) {
      loginRefusal.value = refusal;
      await service.signOut();
      if (mounted) setState(() { _user = null; _ready = true; });
      return;
    }
    if (mounted) setState(() { _user = u; _ready = true; });
  }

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
    if (!_ready) return _waiting();
    final user = _user;
    if (user == null) return AuthScreen(service: service);
    return PushLink(uid: user.uid, child: StreamBuilder<Account?>(
          key: ValueKey(user.uid),
          stream: service.accountStream(user.uid),
          builder: (c, acc) {
            final a = acc.data;
            if (acc.hasError) return _notice('تعذر قراءة الحساب. تحقق من الاتصال ثم أعد المحاولة.');
            final created = user.created;
            switch (profileGate(
              loading: acc.connectionState == ConnectionState.waiting,
              hasProfile: a != null && a.role.isNotEmpty,
              accountAge: created == null ? null : DateTime.now().difference(created),
            )) {
              case ProfileGate.loading:
                return _waiting();
              case ProfileGate.missing:
                return _notice('هذا الحساب ليس له ملف في النسخة الجديدة (ربما سُجّل بجوجل في النسخة القديمة). سجّل الخروج ثم أنشئ حساباً جديداً بالبريد وكلمة السر.');
              case ProfileGate.ok:
                break;
            }
            if (a == null) return _waiting();
            // Nobody confirms an email here: a student's card photo and the
            // admin's attestation are the gate, and for a teacher the admin's
            // approval is the gate. The rules no longer look at the mailbox.
            if (a.suspended) {
              return SuspendedScreen(service: service, account: a);
            }
            // The manager role is the server's: the account document says
            // 'admin'. Such an account opens on the queue it decides; nobody
            // else's screen changes.
            if (a.isAdmin) {
              return ManagerScreen(
                store: newStore(user.uid),
                onSignOut: service.signOut,
                // The manager keeps his teaching space: the queue opens first,
                // and one button takes him to his modules, marks and attendance.
                onTeach: () => Navigator.of(c).push(MaterialPageRoute<void>(
                  builder: (_) => ChangeNotifierProvider(
                    create: (_) => AppState(newStore(user.uid), cacheOwner: accountCacheKey(user.uid)),
                    child: TeacherShell(onSignOut: service.signOut, email: emailOf(user)),
                  ),
                )),
              );
            }
            if (a.isTeacher && !a.approved) {
              return PendingApprovalScreen(service: service, account: a);
            }
            if (a.isStudent && !a.verified) {
              return VerifyCardScreen(service: service, uid: user.uid, account: a);
            }
            if (a.isStudent) {
              return ExitGuard(
                child: StudentHome(
                  source: kUseSupabase ? SupabasePortalSource() : FirestorePortalSource(),
                  account: a,
                  onSignOut: service.signOut,
                ),
              );
            }
            if (!isUniversityEmail(emailOf(user))) {
              return _notice(teacherEmailText);
            }
            return ChangeNotifierProvider(
              key: ValueKey(user.uid),
              create: (_) => AppState(newStore(user.uid), cacheOwner: accountCacheKey(user.uid)),
              child: TeacherShell(onSignOut: service.signOut, email: emailOf(user)),
            );
          },
        ));
  }
}
