import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq_app/screens/portal.dart';

void main() {
  test('a module shows when it fits his profile or he is on the roster', () {
    expect(showsModule(fits: false, state: cardStateOf(hasRecord: false)), isFalse);
    expect(showsModule(fits: false, state: cardStateOf(hasRecord: true)), isTrue);
    expect(cardStateOf(hasRecord: true), CardState.approved);
    expect(cardStateOf(hasRecord: false), CardState.none);
  });
  test('a claim is membership: his card never waits for an approval', () {
    expect(cardStateOfMembership(hasRecord: false, claim: true), CardState.joined);
    expect(cardStateOfMembership(hasRecord: true, claim: false), CardState.joined);
    expect(cardStateOfMembership(hasRecord: true, claim: true), CardState.joined);
    expect(cardStateOfMembership(hasRecord: false, claim: false), CardState.none);
    // A joined module shows even when it no longer fits his profile.
    expect(showsModule(fits: false, state: cardStateOfMembership(hasRecord: false, claim: true)), isTrue);
  });
}
