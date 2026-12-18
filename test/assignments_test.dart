import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq_app/assignments.dart';

void main() {
  test('a group key treats 7, 07 and فوج 7 as the same group', () {
    expect(canonicalGroup('7'), '7');
    expect(canonicalGroup('07'), '7');
    expect(canonicalGroup('فوج 7'), '7');
    expect(canonicalGroup(' فوج 07 '), '7');
    // A sub-group is its own section, never folded into its parent.
    expect(canonicalGroup('فوج 7 · مجموعة 2'), isNot(canonicalGroup('7')));
    expect(canonicalGroup('الفوج 5'), canonicalGroup('الفوج 5'));
    expect(canonicalGroup(''), '');
  });

  test('a year key ignores the spacing people type', () {
    expect(yearKeyOf('ليسانس 1'), yearKeyOf('ليسانس1'));
    expect(yearKeyOf('ليسانس 1'), isNot(yearKeyOf('ليسانس 2')));
  });

  test('assignment and lock ids are deterministic', () {
    expect(Assignment.idOf('w8xh8jg2', 'ليسانس1', 'uid1'), 'w8xh8jg2__ليسانس1__uid1');
    expect(lockIdOf('w8xh8jg2', 'ليسانس1', '3'), 'w8xh8jg2__ليسانس1__3');
  });

  test('the catalog lists the picked groups, and the roster only when none are picked', () {
    expect(catalogGroupsFor(picked: ['3', '1', '2'], rosterGroups: ['9']), ['1', '2', '3']);
    expect(catalogGroupsFor(picked: [], rosterGroups: ['7', '1', '7']), ['1', '7']);
    expect(catalogGroupsFor(picked: ['  '], rosterGroups: []), isEmpty);
  });
}
