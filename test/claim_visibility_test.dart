import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq_app/screens/portal.dart';

void main() {
  test('a module shows when it fits his profile or he is on the roster', () {
    expect(showsModule(fits: false, state: cardStateOf(hasRecord: false)), isFalse);
    expect(showsModule(fits: false, state: cardStateOf(hasRecord: true)), isTrue);
    expect(cardStateOf(hasRecord: true), CardState.approved);
    expect(cardStateOf(hasRecord: false), CardState.none);
  });
}
