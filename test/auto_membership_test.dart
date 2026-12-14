import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq_app/auth_service.dart';
import 'package:rafiq_app/models.dart';
import 'package:rafiq_app/screens/portal.dart';

Account _student({String specialty = 'علوم انسانية', String year = 'ليسانس 1', String group = 'فوج 1'}) =>
    Account(role: 'student', first: 'عبد الرؤوف', last: 'معيوف', bac: '35614219',
        specialty: specialty, year: year, group: group);

CatalogEntry _module({List<String> groups = const ['فوج 1', 'فوج 2'], String specialty = 'علوم انسانية'}) =>
    CatalogEntry(id: 't1', module: 'منهجية البحث', specialty: specialty, year: 'ليسانس 1',
        groups: groups, code: '8734mzds');

void main() {
  test('a module is his when the specialty and one of his groups are his', () {
    expect(fitsProfile(_module(), _student()), isTrue);
    expect(fitsProfile(_module(), _student(group: '2')), isTrue);
    expect(fitsProfile(_module(), _student(group: 'فوج 2')), isTrue);
  });

  test('another group or another specialty keeps him out', () {
    expect(fitsProfile(_module(), _student(group: 'فوج 7')), isFalse);
    expect(fitsProfile(_module(), _student(specialty: 'علم النفس')), isFalse);
  });

  test('a student with no group on his account still sees his specialty', () {
    expect(fitsProfile(_module(), _student(group: '')), isTrue);
  });
}
