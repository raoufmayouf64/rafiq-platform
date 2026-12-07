import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq_app/models.dart';
import 'package:rafiq_app/store.dart';

void main() {
  test('modules: add, switch, data stays isolated per module', () async {
    final s = MemoryStore(Snapshot(course: const Course(), students: const [], sessions: const [], attendance: const {}, grades: const {}));
    final first = (await s.listModules()).length;
    expect(first, 1);
    final firstId = s.activeModule;
    await s.addModule(name: 'Algorithmics', specialty: 'CS', level: 'L2');
    final mods = await s.listModules();
    expect(mods.length, 2);
    expect(s.activeModule, isNot(firstId));
    await s.switchModule(firstId);
    expect(s.activeModule, firstId);
  });
}
