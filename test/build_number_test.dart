import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq_app/update_check.dart';

/// The build the binary says it is must be the build it was built as.
///
/// This is not bookkeeping: the update notice compares the published build
/// against this number, so a binary that says 79 while it is build 82 offers
/// an update to itself on every launch. Build 66 shipped saying 65 and did
/// exactly that; tonight build 82 did it again. The number in the code and the
/// number in pubspec.yaml are now checked against each other by this test.
void main() {
  test('kBuildNumber and kVersionName match pubspec.yaml', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final m = RegExp(r'^version:\s*([0-9]+\.[0-9]+\.[0-9]+)\+([0-9]+)\s*$', multiLine: true)
        .firstMatch(pubspec);
    expect(m, isNotNull, reason: 'pubspec.yaml has no version line of the form x.y.z+N');
    final name = m!.group(1)!;
    final build = int.parse(m.group(2)!);

    expect(kBuildNumber, build,
        reason: 'lib/update_check.dart says build $kBuildNumber but pubspec.yaml says +$build: '
            'the app would offer an update to itself');
    expect(kVersionName, name,
        reason: 'lib/update_check.dart says version $kVersionName but pubspec.yaml says $name');
  });
}
