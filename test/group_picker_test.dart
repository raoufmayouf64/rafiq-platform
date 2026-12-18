import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rafiq_app/assignments.dart';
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

  testWidgets('a group another teacher holds shows as taken and cannot be picked', (t) async {
    var saved = <String>[];
    await t.pumpWidget(wrap(GroupPicker(
      options: const ['1', '2', '3'],
      loadTaken: () async => const [TakenGroup('2', 'أ. بلقاسم')],
      save: (g) async {
        saved = g;
        return GroupClaim(mine: g);
      },
    )));
    await t.pumpAndSettle();
    expect(find.text('الفوج 2'), findsOneWidget);
    expect(find.text('مع أ. بلقاسم'), findsOneWidget);
    expect(find.textContaining('مأخوذ من أستاذ آخر'), findsOneWidget);
    // Tapping the taken group does nothing.
    await t.tap(find.text('الفوج 2'));
    await t.pumpAndSettle();
    await t.tap(find.text('حفظ الأفواج'));
    await t.pumpAndSettle();
    expect(saved, isEmpty);
    await png(t, 'picker_taken_group');
  });

  testWidgets('picking 1 and 3 saves them and says so', (t) async {
    var saved = <String>[];
    await t.pumpWidget(wrap(GroupPicker(
      options: const ['1', '2', '3'],
      loadTaken: () async => const [TakenGroup('2', 'أ. بلقاسم')],
      save: (g) async {
        saved = g;
        return GroupClaim(mine: g);
      },
    )));
    await t.pumpAndSettle();
    await t.tap(find.text('الفوج 1'));
    await t.tap(find.text('الفوج 3'));
    await t.pumpAndSettle();
    await t.tap(find.text('حفظ الأفواج'));
    await t.pumpAndSettle();
    expect(saved, ['1', '3']);
    expect(find.textContaining('حُفظت أفواجك'), findsOneWidget);
    await png(t, 'picker_saved');
  });

  testWidgets('losing a race on save says the group is held by another teacher', (t) async {
    await t.pumpWidget(wrap(GroupPicker(
      options: const ['1', '2'],
      loadTaken: () async => const [],
      save: (g) async => const GroupClaim(mine: ['1'], taken: [TakenGroup('2', 'أ. بلقاسم')]),
    )));
    await t.pumpAndSettle();
    await t.tap(find.text('الفوج 1'));
    await t.tap(find.text('الفوج 2'));
    await t.pumpAndSettle();
    await t.tap(find.text('حفظ الأفواج'));
    await t.pumpAndSettle();
    expect(find.textContaining('الفوج 2 مأخوذ في هذا المقياس من أستاذ آخر'), findsOneWidget);
    await png(t, 'picker_refusal');
  });

  testWidgets('publishing with no groups asks first instead of going quiet', (t) async {
    bool? answer;
    await t.pumpWidget(wrap(Builder(builder: (c) => TextButton(
      onPressed: () async => answer = await confirmPublishToEveryone(c),
      child: const Text('نشر'),
    ))));
    await t.tap(find.text('نشر'));
    await t.pumpAndSettle();
    expect(find.text('ستنشر للجميع'), findsOneWidget);
    expect(find.textContaining('سيظهر لكل طلبة هذا التخصص'), findsOneWidget);
    await png(t, 'publish_to_everyone_warning');
    await t.tap(find.text('إلغاء'));
    await t.pumpAndSettle();
    expect(answer, isFalse);

    await t.tap(find.text('نشر'));
    await t.pumpAndSettle();
    await t.tap(find.text('نشر للجميع'));
    await t.pumpAndSettle();
    expect(answer, isTrue);
  });
}
