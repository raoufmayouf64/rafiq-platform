/// What to tell someone whose sign-in attempt failed.
///
/// The server decides why it refused, and it refuses in its own words. This
/// file turns those words into one honest Arabic line each, so the screen never
/// says «خطأ غير متوقع» for something as ordinary as a mistyped password.
///
/// One thing the server deliberately will not say: whether an address is
/// registered. Supabase answers «Invalid login credentials» for a wrong
/// password and for an address that has no account, on purpose, so a stranger
/// cannot use the login screen to find out who has an account here. So the line
/// for that case names both possibilities instead of guessing one.
library;

enum SignInFailure {
  /// Wrong password, or no account for that address. The server does not say
  /// which, and neither do we.
  wrongCredentials,

  /// The account exists and the password was right, but the mailbox was never
  /// confirmed.
  emailNotConfirmed,

  /// Too many attempts in a short time.
  rateLimited,

  /// The phone could not reach the server at all.
  network,

  /// Anything else: the attempt failed, and the line says so without blaming
  /// the connection for a refusal that came back from the server.
  unknown,
}

String signInFailureText(SignInFailure f) => switch (f) {
      SignInFailure.wrongCredentials =>
        'كلمة السر غالطة، أو ما كاينش حساب بهذا البريد. تحقق من الاثنين.',
      SignInFailure.emailNotConfirmed => 'لازم تأكّد بريدك الأول، ومن بعد عاود الدخول.',
      SignInFailure.rateLimited => 'جرّبت بزاف. عاود بعد شوية.',
      SignInFailure.network => 'ما قدرناش نوصلو، تحقق من الاتصال.',
      SignInFailure.unknown => 'ما قدرناش ندخلوك. المحاولة ما نجحتش، عاود جرّب.',
    };

/// Which of those happened, read from what the server or the socket threw.
SignInFailure classifySignIn(Object e) {
  final s = e.toString().toLowerCase();

  bool has(List<String> needles) => needles.any(s.contains);

  if (has(const [
    'socketexception',
    'clientexception',
    'failed host lookup',
    'connection refused',
    'network is unreachable',
    'xmlhttprequest error',
    'handshake',
    'timeout',
    'timed out',
  ])) {
    return SignInFailure.network;
  }
  if (has(const [
    'email not confirmed',
    'email_not_confirmed',
    'email not verified',
  ])) {
    return SignInFailure.emailNotConfirmed;
  }
  if (has(const [
    'too many requests',
    'rate limit',
    'rate_limit',
    'over_email_send_rate_limit',
    '429',
  ])) {
    return SignInFailure.rateLimited;
  }
  if (has(const [
    'invalid login credentials',
    'invalid_credentials',
    'invalid-credential',
    'wrong-password',
    'wrong password',
    'user-not-found',
    'user not found',
    'invalid grant',
  ])) {
    return SignInFailure.wrongCredentials;
  }
  return SignInFailure.unknown;
}

/// The line the screen shows for this failure.
String signInText(Object e) => signInFailureText(classifySignIn(e));
