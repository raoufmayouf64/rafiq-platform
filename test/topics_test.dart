import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq_app/calc.dart';
import 'package:rafiq_app/models.dart';

List<Topic> topics(int n) => [for (var i = 1; i <= n; i++) Topic(title: 'موضوع $i')];

List<Student> group(List<String> regNos) => [
      for (final r in regNos) Student(id: 's$r', regNo: r, firstName: 'ط', lastName: r, group: 'ف1')
    ];

void main() {
  test('teams of three in registration order', () {
    final teams = Calc.teamsOf(group(['7', '1', '4', '2', '9', '3']));
    expect(teams.length, 2);
    expect([for (final t in teams[0]) t.regNo], ['1', '2', '3']);
    expect([for (final t in teams[1]) t.regNo], ['4', '7', '9']);
  });

  test('a remainder of two stays a team of two', () {
    final teams = Calc.teamsOf(group(['1', '2', '3', '4', '5']));
    expect(teams.length, 2);
    expect(teams[1].length, 2);
  });

  test('a single leftover student joins the team before him, never alone', () {
    final teams = Calc.teamsOf(group(['1', '2', '3', '4']));
    expect(teams.length, 1);
    expect(teams.single.length, 4);
    final four = Calc.teamsOf(group(['1', '2', '3', '4', '5', '6', '7']));
    expect(four.length, 2);
    expect(four.last.length, 4);
    expect(four.every((t) => t.length >= 2), isTrue);
  });

  test('thirty students over twelve topics: ten teams of three, none shared', () {
    final g = group([for (var i = 1; i <= 30; i++) '$i']);
    final teams = Calc.teamsOf(g);
    expect(teams.length, 10);
    expect(teams.every((t) => t.length == 3), isTrue);
    expect([for (final t in teams) ...t].map((s) => s.id).toSet().length, 30);
    final s = Snapshot(students: g, course: Course(topics: topics(12)));
    final used = <String>{};
    for (final st in g) {
      final t = Calc.topicOfStudent(s, st.id)!;
      used.add(t.topic.title);
      expect(t.sharedTeams, 1); // ten teams, twelve topics: nobody shares
      expect(t.team.length, 3);
    }
    expect(used.length, 10); // two topics stay unused in this group
  });

  test('more teams than topics cycles back and both teams see it shared', () {
    final g = group([for (var i = 1; i <= 21; i++) '$i']); // 7 teams
    final s = Snapshot(students: g, course: Course(topics: topics(3)));
    final first = Calc.topicOfStudent(s, 's1')!;
    final fourth = Calc.topicOfStudent(s, 's10')!;
    expect(first.topic.title, 'موضوع 1');
    expect(fourth.topic.title, 'موضوع 1');
    expect(first.sharedTeams, 3);
    expect(fourth.sharedTeams, 3);
    expect(Calc.topicOfStudent(s, 'zz'), isNull);
  });

  test('the old flat title list still reaches the students', () {
    final s = Snapshot(
      students: const [Student(id: 'a', regNo: '1', firstName: 'س', lastName: 'ح', group: 'ف1')],
      course: Course(researchTitles: const ['عنوان قديم']),
    );
    final course = Course.fromMap({...s.course.toMap()});
    expect(course.topics.single.title, 'عنوان قديم');
  });
}
