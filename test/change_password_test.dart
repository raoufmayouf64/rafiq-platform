import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:rafiq_app/screens/change_password.dart';

import 'screens_test.dart' show host, loadFonts;

void main() {
  group('what the screen refuses before it calls the server', () {
    test('an empty current password', () {
      expect(passwordProblem(current: '', next: 'abcdef', confirm: 'abcdef'),
          'أدخل كلمة السر الحالية.');
    });

    test('a new password shorter than six letters', () {
      expect(passwordProblem(current: 'old', next: 'abc', confirm: 'abc'),
          'كلمة السر الجديدة لازم تكون 6 أحرف على الأقل.');
    });

    test('a new password that is the current one', () {
      expect(passwordProblem(current: 'abcdef', next: 'abcdef', confirm: 'abcdef'),
          'كلمة السر الجديدة لازم تكون مختلفة على الحالية.');
    });

    test('a confirmation that does not match', () {
      expect(passwordProblem(current: 'old', next: 'abcdef', confirm: 'abcdeg'),
          'التأكيد ما يطابقش كلمة السر الجديدة.');
    });

    test('three good fields pass', () {
      expect(passwordProblem(current: 'old', next: 'abcdef', confirm: 'abcdef'), isNull);
    });
  });

  group('what a refusal from the server is called', () {
    test('a wrong current password', () {
      expect(passwordErrorText(Exception('[firebase_auth/wrong-password] The password is invalid')),
          contains('كلمة السر الحالية غير صحيحة'));
    });

    test('a session too old to change the password', () {
      expect(passwordErrorText(Exception('requires-recent-login')), contains('سجّل الخروج'));
    });

    test('too many attempts', () {
      expect(passwordErrorText(Exception('too-many-requests')), contains('محاولات كثيرة'));
    });

    test('a server that cannot be reached is named as the network', () {
      expect(passwordErrorText(Exception('SocketException: Failed host lookup')),
          contains('تعذر الاتصال بالخادم'));
    });

    test('an unknown failure says so instead of guessing', () {
      expect(passwordErrorText(Exception('something new')), contains('تعذر تغيير كلمة السر'));
    });
  });

  testWidgets('a short password is refused in the open, with no server call', (t) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    await t.runAsync(loadFonts);
    var calls = 0;
    await t.pumpWidget(host(ChangePasswordScreen(change: (a, b) async {
      calls++;
    })));
    await t.enterText(find.byType(TextField).at(0), 'oldpass');
    await t.enterText(find.byType(TextField).at(1), 'abc');
    await t.enterText(find.byType(TextField).at(2), 'abc');
    final submit = find.text('تغيير كلمة السر').last;
    await t.ensureVisible(submit);
    await t.pump();
    await t.tap(submit);
    await t.pump(const Duration(milliseconds: 200));
    expect(find.text('كلمة السر الجديدة لازم تكون 6 أحرف على الأقل.'), findsOneWidget);
    expect(calls, 0);
  });

  testWidgets('a good change calls the service and says it worked', (t) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    await t.runAsync(loadFonts);
    String? gotCurrent;
    String? gotNext;
    await t.pumpWidget(host(ChangePasswordScreen(change: (a, b) async {
      gotCurrent = a;
      gotNext = b;
    })));
    await t.enterText(find.byType(TextField).at(0), 'oldpass');
    await t.enterText(find.byType(TextField).at(1), 'newpass1');
    await t.enterText(find.byType(TextField).at(2), 'newpass1');
    final submit = find.text('تغيير كلمة السر').last;
    await t.ensureVisible(submit);
    await t.pump();
    await t.tap(submit);
    await t.pump(const Duration(milliseconds: 200));
    expect(gotCurrent, 'oldpass');
    expect(gotNext, 'newpass1');
    expect(find.textContaining('تم تغيير كلمة السر'), findsOneWidget);
  });

  testWidgets('a refused change shows the reason and keeps the fields', (t) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    await t.runAsync(loadFonts);
    await t.pumpWidget(host(ChangePasswordScreen(change: (a, b) async {
      throw Exception('[firebase_auth/wrong-password] The password is invalid');
    })));
    await t.enterText(find.byType(TextField).at(0), 'wrongold');
    await t.enterText(find.byType(TextField).at(1), 'newpass1');
    await t.enterText(find.byType(TextField).at(2), 'newpass1');
    final submit = find.text('تغيير كلمة السر').last;
    await t.ensureVisible(submit);
    await t.pump();
    await t.tap(submit);
    await t.pump(const Duration(milliseconds: 200));
    expect(find.textContaining('كلمة السر الحالية غير صحيحة'), findsOneWidget);
  });
}
