import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq_app/models.dart';
import 'package:rafiq_app/scope.dart';

Student st(String group) => Student(id: 'id-$group', regNo: 'r', firstName: 'أ', lastName: 'ب', group: group);

void main() {
  test('everyone allows every group, which is what the app does today', () {
    const s = GroupScope.everyone;
    expect(s.restricted, isFalse);
    expect(s.allowsStudent(st('1')), isTrue);
    expect(s.allowsStudent(st('مجموعة أ')), isTrue);
    expect(s.allowsStudent(st('')), isTrue);
    expect(s.allowsSession(const Session(id: 'x', number: 1, date: '2026-12-18')), isTrue);
  });

  test('a restricted scope reads only its own groups, reduced the same way', () {
    final s = GroupScope.groups(['فوج 1', '07']);
    expect(s.restricted, isTrue);
    expect(s.allowsStudent(st('1')), isTrue);
    expect(s.allowsStudent(st('01')), isTrue);
    expect(s.allowsStudent(st('فوج 7')), isTrue);
    expect(s.allowsStudent(st('2')), isFalse);
    expect(s.allowsStudent(st('مجموعة أ')), isFalse);
    // No teacher can hold «no group», so an ungrouped student is outside.
    expect(s.allowsStudent(st('')), isFalse);
  });

  test('sessions follow the groups they were held for', () {
    final s = GroupScope.groups(['1']);
    expect(s.allowsSession(const Session(id: 'a', number: 1, date: 'd', groups: ['فوج 1'])), isTrue);
    expect(s.allowsSession(const Session(id: 'b', number: 2, date: 'd', groups: ['1', '2'])), isTrue);
    expect(s.allowsSession(const Session(id: 'c', number: 3, date: 'd', groups: ['2'])), isFalse);
    // A session with no group recorded was the whole module and still reads.
    expect(s.allowsSession(const Session(id: 'd', number: 4, date: 'd')), isTrue);
  });

  test('an empty group list makes a scope that allows nothing', () {
    final s = GroupScope.groups(const []);
    expect(s.restricted, isTrue);
    expect(s.allowsStudent(st('1')), isFalse);
  });
}
