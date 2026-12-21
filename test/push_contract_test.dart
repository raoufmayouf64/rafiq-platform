import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The push contract, written down once and checked against both sides.
///
/// Three times tonight the SQL and the function disagreed about a name: the
/// credential, then the key that carries the account id. Both sides live in
/// this repository, so the disagreement is checkable here instead of on his
/// phone. If either file changes a name, this test fails before anything is
/// deployed.
void main() {
  final sql = File('supabase/push.sql').readAsStringSync();
  final ts = File('supabase/functions/push/index.ts').readAsStringSync();

  Set<String> writtenByPushTo() {
    final start = sql.indexOf('create or replace function public.push_to(');
    expect(start, greaterThan(-1), reason: 'push_to is not in push.sql');
    final from = sql.indexOf('jsonb_build_object(', start);
    final to = sql.indexOf(');', from);
    final seg = sql.substring(from, to);
    return RegExp(r"'([a-z_]+)'\s*,")
        .allMatches(seg)
        .map((m) => m.group(1)!)
        .toSet();
  }

  Set<String> readByFunction() => RegExp(r'input\.([a-z]+)')
      .allMatches(ts)
      .map((m) => m.group(1)!)
      .toSet();

  test('the body keys push_to writes are the keys the function reads', () {
    expect(writtenByPushTo(), readByFunction());
    // The account id travels as "to": the function reads input.to and nothing
    // else, so a body that says "uid" is a 400 with no notification sent.
    expect(writtenByPushTo(), contains('to'));
    expect(writtenByPushTo(), isNot(contains('uid')));
  });

  test('the shared word travels in one header both sides spell the same', () {
    expect(sql, contains("'x-push-secret'"));
    expect(ts, contains("'x-push-secret'"));
    expect(ts, contains("req.headers.get('x-push-secret')"));
  });

  test('there is exactly one sender credential, and it is the service account', () {
    expect(ts, contains('FCM_SERVICE_ACCOUNT'));
    // The function reaches no database at all: the tokens arrive in the body.
    expect(ts.contains('SUPABASE_SERVICE_ROLE_KEY'), isFalse,
        reason: 'the function must not need a service key: push_to sends the tokens');
    expect(RegExp(r'GOOGLE_(CLIENT_ID|CLIENT_SECRET|REFRESH_TOKEN)').hasMatch(ts), isFalse,
        reason: 'the refresh-token path was removed on purpose: one credential, one way to fail');
  });

  test('every trigger hands push_to a profile id, never a word', () {
    final calls = RegExp(r'perform public\.push_to\(').allMatches(sql);
    expect(calls.length, greaterThanOrEqualTo(5));
    for (final m in calls) {
      var i = m.end;
      while (i < sql.length && (sql[i] == ' ' || sql[i] == '\n')) {
        i++;
      }
      final first = sql.substring(i, i + 1);
      expect(first, isNot("'"), reason: 'a trigger is sending a text literal as the account id');
      expect(first, isNot('"'));
    }
  });

  test('the function answers with words, not bare codes', () {
    expect(ts, contains('no device tokens for that account'));
    expect(ts, contains('FCM_SERVICE_ACCOUNT is not set'));
  });
}
