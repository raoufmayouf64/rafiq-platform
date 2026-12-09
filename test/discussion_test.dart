import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq_app/discussion.dart';

void main() {
  test('teacher and student post into the same module thread', () async {
    final space = MemoryDiscussion();
    discussionSource = space;
    await space.join('m1', uid: 's1', reg: 'R1', name: 'خولة');
    await space.send('m1', 'سؤال حول المقياس', asTeacher: false, uid: 's1', name: 'خولة');
    await space.send('m1', 'نعم، تفضل', asTeacher: true, uid: 't1', name: 'الأستاذ');
    final msgs = await space.watch('m1').first;
    expect(msgs.length, 2);
    expect(msgs.first.byTeacher, isFalse);
    expect(msgs.first.name, 'خولة');
    expect(msgs.last.byTeacher, isTrue);
    expect(space.members('m1')['s1'], 'خولة');
  });

  test('each module keeps its own thread', () async {
    final space = MemoryDiscussion();
    discussionSource = space;
    await space.send('m1', 'في المقياس الأول', asTeacher: true, uid: 't1', name: 'الأستاذ');
    await space.send('m2', 'في المقياس الثاني', asTeacher: true, uid: 't1', name: 'الأستاذ');
    expect((await space.watch('m1').first).single.text, 'في المقياس الأول');
    expect((await space.watch('m2').first).single.text, 'في المقياس الثاني');
  });

  test('an empty or oversized message is refused', () async {
    final space = MemoryDiscussion();
    expect(() => space.send('m1', '   ', asTeacher: true, uid: 't1', name: 'الأستاذ'), throwsArgumentError);
    expect(() => space.send('m1', 'ا' * (kSpaceMaxLen + 1), asTeacher: true, uid: 't1', name: 'الأستاذ'),
        throwsArgumentError);
  });
}
