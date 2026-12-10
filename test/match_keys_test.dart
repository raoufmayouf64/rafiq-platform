import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq_app/models.dart';

void main() {
  test('a specialty typed two ways is one specialty', () {
    expect(Student.matchKey('جذع مشترك علوم إنسانية'), Student.matchKey('علوم انسانية'));
    expect(Student.matchKey('كلية علوم انسانية'), Student.matchKey('علوم إنسانية'));
    expect(Student.matchKey('علوم انسانية'), isNot(Student.matchKey('علوم سياسية')));
  });

  test('a year is compared by its number', () {
    expect(Student.yearKey('ليسانس 1'), '1');
    expect(Student.yearKey('اولى'), '1');
    expect(Student.yearKey('السنة الأولى'), '1');
    expect(Student.yearKey('ليسانس 2'), '2');
    expect(Student.yearKey('اولى'), isNot(Student.yearKey('ليسانس 2')));
  });

  test('a master year is not a licence year with the same number', () {
    expect(Student.yearFits('اولى', 'ليسانس 1'), isTrue);
    expect(Student.yearFits('السنة الأولى', 'ليسانس 1'), isTrue);
    expect(Student.yearFits('ماستر 1', 'ليسانس 1'), isFalse);
    expect(Student.yearFits('ليسانس 2', 'ليسانس 1'), isFalse);
    expect(Student.yearFits('', 'ليسانس 1'), isTrue);
  });

  test('the published module reaches the student who typed it differently', () {
    const e = CatalogEntry(
      id: 'c',
      module: 'مدخل الى علم المكتبات',
      specialty: 'جذع مشترك علوم إنسانية',
      year: 'ليسانس 1',
      groups: ['1'],
      code: 'nddkp3wq',
    );
    expect(e.matches(specialty: 'علوم انسانية', year: 'اولى', group: '1'), isTrue);
    expect(e.matches(specialty: 'علوم سياسية', year: 'اولى', group: '1'), isFalse);
    expect(e.matches(specialty: 'علوم انسانية', year: 'ليسانس 2', group: '1'), isFalse);
    expect(e.matches(specialty: 'علوم انسانية', year: 'ماستر 1', group: '1'), isFalse);
  });
}
