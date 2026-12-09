import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq_app/store.dart';
import 'package:rafiq_app/models.dart';

void main() {
  test('deleting a module drops it and falls back to the remaining one', () async {
    final store = MemoryStore(const Snapshot(course: Course(name: 'أول')));
    final second = await store.addModule(name: 'ثاني', specialty: 'ت', level: 'س');
    expect(store.activeModule, second);
    expect((await store.listModules()).length, 2);
    await store.deleteModule(second);
    final left = await store.listModules();
    expect(left.length, 1);
    expect(left.single.id, 'main');
    expect(store.activeModule, 'main');
  });

  test('deleting the last module leaves a clean empty module, not a crash', () async {
    final store = MemoryStore(const Snapshot(course: Course(name: 'وحيد')));
    await store.deleteModule('main');
    final left = await store.listModules();
    expect(left.length, 1);
    expect(store.activeModule, 'main');
  });
}
