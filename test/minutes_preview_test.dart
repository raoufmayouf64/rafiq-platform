import 'dart:io';

import 'package:flutter/services.dart' show rootBundle;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq_app/minutes.dart';
import 'package:rafiq_app/screens/minutes_page.dart';
import 'package:rafiq_app/structure.dart';

import 'screens_test.dart' show host, shot, loadFonts, seeded;

/// The محضر as he will see it, drawn from the same sample roster the other
/// previews use, so the layout can be judged before anything ships.
void main() {
  testWidgets('minutes preview', (t) async {
    t.view.physicalSize = const Size(794, 1123);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.runAsync(loadFonts);
    final app = (await t.runAsync(seeded))!;
    final s = app.snap;
    final groups = Minutes.groupsOf(s);
    expect(groups, isNotEmpty);
    final m = Minutes(
      snap: s,
      course: s.course,
      structure: UniStructure.empty,
      teacherName: s.course.profName.isEmpty ? 'أستاذ المقياس' : s.course.profName,
      date: DateTime(2026, 12, 20),
      group: groups.first,
    );
    final pageKey = GlobalKey();
    await t.pumpWidget(host(Center(child: RepaintBoundary(key: pageKey, child: MinutesPage(m: m)))));
    await t.pump(const Duration(milliseconds: 200));

    // The emblem is a bundled asset: load it the way the app has it on the
    // phone, then draw the page again before it is captured.
    await t.runAsync(() async {
      final data = await rootBundle.load('assets/univ_emblem.png');
      await precacheImage(MemoryImage(data.buffer.asUint8List()), t.element(find.byType(MinutesPage)));
    });
    await t.pump(const Duration(milliseconds: 300));

    await shot(t, 'mp1_minutes');
    expect(m.rows, isNotEmpty);
    expect(m.passed + m.failed + m.ungraded, m.rows.length);

    // The PDF the button makes, written out so it can be opened and looked at
    // rather than assumed: the sheet is captured, then placed on an A4 page.
    final out = Platform.environment['SHOTS'];
    if (out == null) return;
    final bytes = await t.runAsync(() => minutesPdfFrom(pageKey));
    await t.runAsync(() async {
      File('$out/minutes.pdf').writeAsBytesSync(bytes!);
    });
  });
}
