import 'package:flutter_test/flutter_test.dart';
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
}
