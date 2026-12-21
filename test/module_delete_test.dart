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

  test('deleting the last module leaves the account empty, and nothing is put back', () async {
    final store = MemoryStore(const Snapshot(course: Course(name: 'وحيد')));
    await store.deleteModule('main');
    final left = await store.listModules();
    // A new account starts with no module, and an account that deletes its
    // last one lands in the same state: the empty screen with the add button.
    expect(left, isEmpty);
    expect(store.activeModule, '');
  });

  test('a new account starts with no module at all', () async {
    final store = MemoryStore.empty();
    expect(await store.listModules(), isEmpty);
    expect(store.activeModule, '');
    final id = await store.addModule(name: 'تحليل رياضي', specialty: 'رياضيات', level: 'ليسانس 1');
    expect(store.activeModule, id);
    expect((await store.listModules()).length, 1);
  });
}
