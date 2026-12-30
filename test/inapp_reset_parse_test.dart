import 'package:flutter_test/flutter_test.dart';

import 'package:rafiq_app/inapp_reset.dart';

/// The email link Firebase sends when the app handles the action is a Hosting
/// link that wraps the action URL inside `link`. Both shapes must give the code.
void main() {
  const code = 'ABC123oobCode';
  final inner = 'https://rafiq-platform-cad61.firebaseapp.com/__/auth/action'
      '?mode=resetPassword&oobCode=$code&apiKey=KEY&lang=ar';
  final wrapped = 'https://rafiq-platform-cad61.firebaseapp.com/__/auth/links'
      '?link=${Uri.encodeComponent(inner)}&apn=com.rafiq.platform&amv=1';

  test('reads the code from the wrapped Hosting link', () {
    final link = ResetLink.parse(wrapped);
    expect(link, isNotNull);
    expect(link!.code, code);
    expect(link.mode, 'resetPassword');
  });

  test('reads the code from a plain action link', () {
    final link = ResetLink.parse(inner);
    expect(link?.code, code);
  });

  test('ignores a link that is not a password reset', () {
    final other = 'https://rafiq-platform-cad61.firebaseapp.com/__/auth/links'
        '?link=${Uri.encodeComponent('https://x/__/auth/action?mode=verifyEmail&oobCode=$code')}';
    expect(ResetLink.parse(other), isNull);
  });

  test('ignores a link with no code', () {
    expect(ResetLink.parse('https://example.com/'), isNull);
    expect(ResetLink.parse(null), isNull);
  });
}
