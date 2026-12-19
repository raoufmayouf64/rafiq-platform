import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rafiq_app/assignments.dart';
import 'package:rafiq_app/design_system.dart';
import 'package:rafiq_app/screens/group_picker.dart';
import 'package:rafiq_app/theme.dart';

final out = Platform.environment['SHOTS'];
final key = GlobalKey();

Future<void> png(WidgetTester t, String name) async {
  if (out == null) return;
  await t.runAsync(() async {
    final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 2);
    final d = await img.toByteData(format: ui.ImageByteFormat.png);
    File('$out/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(d!.buffer.asUint8List());
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final l = FontLoader('Tajawal');
    for (final f in ['Regular', 'Medium', 'Bold']) {
      l.addFont(rootBundle.load('assets/fonts/Tajawal-$f.ttf'));
    }
    await l.load();
  });

  Widget wrap(Widget c) => RepaintBoundary(
        key: key,
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildTheme(),
            home: Scaffold(body: SingleChildScrollView(padding: const EdgeInsets.all(16), child: c)),
          ),
        ),
      );

  testWidgets('nothing is suggested: with no groups of his own the row is empty', (t) async {
    List<String>? saved;
    await t.pumpWidget(wrap(GroupPicker(
      options: const ['1', '2', '3'],
      loadTaken: () async => const [],
      save: (g) async {
        saved = g;
        return GroupClaim(mine: g);
      },
    )));
    await t.pumpAndSettle();
    // The platform's list is not offered, and no «مختارة 0» placeholder chip.
    expect(find.text('فوج 1'), findsNothing);
    expect(find.text('فوج 2'), findsNothing);
    expect(find.text('فوج 3'), findsNothing);
    expect(find.byType(DsChoiceChip), findsNothing);
    expect(find.text('مختارة 0'), findsOneWidget);

    // The field and its add control are the only way in.
    await t.enterText(find.byType(TextField), 'مجموعة أ');
    await t.testTextInput.receiveAction(TextInputAction.done);
    await t.pumpAndSettle();
    expect(find.text('مجموعة أ'), findsOneWidget);
    expect(find.text('مختارة 1'), findsOneWidget);

    await t.tap(find.text('حفظ الأفواج'));
    await t.pumpAndSettle();
    expect(saved, ['مجموعة أ']);
    await png(t, 'picker_typed_arabic');
  });

  testWidgets('two typed names become the two chips and are saved as typed', (t) async {
    List<String>? saved;
    await t.pumpWidget(wrap(GroupPicker(
      options: const ['1', '2', '3'],
      loadTaken: () async => const [],
      save: (g) async {
        saved = g;
        return GroupClaim(mine: g);
      },
    )));
    await t.pumpAndSettle();

    for (final name in ['مجموعة أ', '7']) {
      await t.enterText(find.byType(TextField), name);
      await t.testTextInput.receiveAction(TextInputAction.done);
      await t.pumpAndSettle();
    }
    // The Arabic name reads as typed; the digits-only name reads «فوج 7».
    expect(find.text('مجموعة أ'), findsOneWidget);
    expect(find.text('فوج 7'), findsOneWidget);
    expect(find.text('مختارة 2'), findsOneWidget);

    await t.tap(find.text('حفظ الأفواج'));
    await t.pumpAndSettle();
    expect(saved, ['مجموعة أ', '7']);
    await png(t, 'picker_two_typed');
  });

  testWidgets('a name another teacher holds is refused, and says so', (t) async {
    await t.pumpWidget(wrap(GroupPicker(
      options: const ['1', '2'],
      loadTaken: () async => const [],
      save: (g) async => const GroupClaim(mine: [], taken: [TakenGroup('2', 'أ. بلقاسم')]),
    )));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), '2');
    await t.testTextInput.receiveAction(TextInputAction.done);
    await t.pumpAndSettle();
    await t.tap(find.text('حفظ الأفواج'));
    await t.pumpAndSettle();
    expect(find.textContaining('«فوج 2» مأخوذ في هذا المقياس من أستاذ آخر'), findsOneWidget);
    await png(t, 'picker_refusal');
  });

  testWidgets('groups already held elsewhere are listed, not offered as chips', (t) async {
    await t.pumpWidget(wrap(GroupPicker(
      options: const ['1', '2', '3'],
      loadTaken: () async => const [TakenGroup('2', 'أ. بلقاسم')],
      save: (g) async => GroupClaim(mine: g),
    )));
    await t.pumpAndSettle();
    expect(find.text('فوج 2'), findsNothing);
    expect(find.textContaining('مأخوذ من أستاذ آخر'), findsOneWidget);
    expect(find.textContaining('أ. بلقاسم'), findsOneWidget);
  });
}
