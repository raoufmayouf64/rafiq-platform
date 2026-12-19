import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rafiq_app/reports.dart';
import 'package:rafiq_app/screens/about.dart';
import 'package:rafiq_app/theme.dart' show darkMode;
import 'screens_test.dart' show host, shot, loadFonts;

class _FakeReports implements ReportsSource {
  final sent = <String>[];
  @override
  Future<void> send({required String text, required String name, required String role}) async => sent.add(text);
  @override
  Stream<List<ProblemReport>> watch() => const Stream.empty();
  @override
  Future<void> markRead(String id) async {}
}

void main() {
  testWidgets('about preview: entrance, mid, settled, bottom', (t) async {
    // A canvas tall enough for the whole card: he judges the finished screen,
    // not a cropped one.
    t.view.physicalSize = const Size(1080, 3100);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    await t.runAsync(loadFonts);

    // The voice-over cannot play in a test run, so stand it in: the stop pill
    // is part of the screen he sees.
    AboutVoice.start = () async => () {};
    addTearDown(() => AboutVoice.start = () async => null);

    darkMode.value = false;
    await t.pumpWidget(host(AboutScreen(reports: _FakeReports())));
    await shot(t, 'about1_first');

    await t.pump(const Duration(milliseconds: 300));
    await shot(t, 'about2_mid');

    await t.pump(const Duration(milliseconds: 1100));
    await shot(t, 'about3_settled');

    // What «عندي مشكل» opens.
    await t.ensureVisible(find.text('عندي مشكل'));
    await t.pump();
    await t.tap(find.text('عندي مشكل'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    expect(find.text('أرسل'), findsOneWidget);
    await shot(t, 'about4_problem');

  });
}
