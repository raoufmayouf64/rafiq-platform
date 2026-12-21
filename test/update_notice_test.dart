import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq_app/update_check.dart';
import 'package:rafiq_app/update_notice.dart';

void main() {
  test('a newer build is offered, an older or equal one is not', () {
    expect(shouldShowUpdate(latest: 51, installed: 50), isTrue);
    expect(shouldShowUpdate(latest: 50, installed: 50), isFalse);
    expect(shouldShowUpdate(latest: 49, installed: 50), isFalse);
  });

  test('a dismissed build is not offered again, the next one is', () {
    expect(shouldShowUpdate(latest: 51, installed: 50, dismissed: 51), isFalse);
    expect(shouldShowUpdate(latest: 51, installed: 50, dismissed: 50), isTrue);
    expect(shouldShowUpdate(latest: 52, installed: 50, dismissed: 51), isTrue);
  });

  /// The real numbers, so the bug that bit tonight cannot come back quietly: a
  /// binary on the published build is offered nothing, a device one build
  /// behind is offered it once, and «لاحقًا» keeps it quiet.
  test('the published build is never offered to a device already on it', () {
    final published = kBuildNumber; // what the update pointer serves
    expect(shouldShowUpdate(latest: published, installed: kBuildNumber), isFalse);
    expect(shouldShowUpdate(latest: published, installed: 80), isTrue);
    expect(shouldShowUpdate(latest: published, installed: 80, dismissed: published), isFalse);
    // A binary whose own number lags behind what was published is exactly the
    // failure: it keeps offering the build it already is.
    expect(shouldShowUpdate(latest: kBuildNumber, installed: 79), isTrue,
        reason: 'this is why kBuildNumber must equal the pubspec build');
  });
}
