import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq_app/auth_service.dart';
import 'package:rafiq_app/signin_error.dart';

/// Every real outcome of a sign-in attempt has its own line, and a generic
/// error can never quietly come back: each case is asserted by its exact words.
void main() {
  test('a wrong password or an unknown address says so', () {
    expect(signInText(Exception('Invalid login credentials')),
        'كلمة السر غالطة، أو ما كاينش حساب بهذا البريد. تحقق من الاثنين.');
    expect(signInText(Exception('AuthApiException(message: Invalid login credentials, statusCode: 400)')),
        'كلمة السر غالطة، أو ما كاينش حساب بهذا البريد. تحقق من الاثنين.');
  });

  test('an unconfirmed mailbox asks for confirmation', () {
    expect(signInText(Exception('Email not confirmed')),
        'لازم تأكّد بريدك الأول، ومن بعد عاود الدخول.');
  });

  test('too many attempts asks him to wait', () {
    expect(signInText(Exception('Too many requests')), 'جرّبت بزاف. عاود بعد شوية.');
    expect(signInText(Exception('AuthApiException(statusCode: 429)')), 'جرّبت بزاف. عاود بعد شوية.');
  });

  test('an unreachable server says the connection is the problem', () {
    expect(signInText(Exception('SocketException: Failed host lookup')),
        'ما قدرناش نوصلو، تحقق من الاتصال.');
    expect(signInText(Exception('ClientException with SocketException')),
        'ما قدرناش نوصلو، تحقق من الاتصال.');
  });

  test('anything else fails without pretending it was the connection', () {
    final t = signInText(Exception('weird thing'));
    expect(t, 'ما قدرناش ندخلوك. المحاولة ما نجحتش، عاود جرّب.');
    expect(t.contains('الاتصال'), isFalse);
  });

  test('the sign-in screen gets those lines through authError too', () {
    expect(authError(Exception('Invalid login credentials')),
        'كلمة السر غالطة، أو ما كاينش حساب بهذا البريد. تحقق من الاثنين.');
    expect(authError(Exception('Email not confirmed')), 'لازم تأكّد بريدك الأول، ومن بعد عاود الدخول.');
    // No generic «خطأ غير متوقع» with a type name as the whole answer.
    expect(authError(Exception('weird thing')).contains('خطأ غير متوقع'), isFalse);
  });
}
