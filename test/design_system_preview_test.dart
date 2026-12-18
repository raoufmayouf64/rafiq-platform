import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq_app/design_system.dart';
import 'package:rafiq_app/theme.dart';
import 'screens_test.dart' show host, shot, loadFonts;

/// A frame of the design system itself: the tokens and the components every
/// screen is now built from, so the direction can be checked in one picture.
void main() {
  testWidgets('design system sheet', (t) async {
    t.view.physicalSize = const Size(1080, 2600);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    await t.runAsync(loadFonts);
    final add = TextEditingController();

    Widget sheet() => DsPage(
          title: 'نظام التصميم',
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            DsCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                DsHead(
                  icon: Icons.groups_2_outlined,
                  title: 'عنوان البطاقة',
                  subtitle: 'سطر رمادي يشرح باختصار',
                  pill: 'مختارة 2',
                ),
                const SizedBox(height: Ds.s4),
                Wrap(spacing: 9, runSpacing: 9, children: [
                  DsChoiceChip(label: 'الفوج 01', selected: true, onTap: () {}),
                  DsChoiceChip(label: 'الفوج 03', onTap: () {}),
                  const DsChoiceChip(label: 'الفوج 4', note: 'مع أ. حمادي', locked: true),
                ]),
                const SizedBox(height: Ds.s4),
                DsAddRow(controller: add, hint: 'فوج آخر', onSubmit: () {}),
                const SizedBox(height: 14),
                const DsInfoRow('شرح هادئ بدل التحذير الأحمر: هذا الفوج مأخوذ من أستاذ آخر.'),
                const SizedBox(height: 18),
                DsPrimary(label: 'الإجراء الأساسي', onPressed: () {}, icon: Icons.check),
              ]),
            ),
            const SizedBox(height: 14),
            DsCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text('المقاسات', style: Ds.h3),
                const SizedBox(height: 10),
                Text('عنوان أول', style: Ds.h1),
                Text('عنوان ثان', style: Ds.h2),
                Text('نص عادي يقرأ بارتياح على الشاشة', style: Ds.text),
                Text('سطر ثانوي رمادي', style: Ds.sub),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(child: Text('17.50', style: Ds.stat)),
                  DsPill('من 20'),
                ]),
                const SizedBox(height: 12),
                Wrap(spacing: 8, children: [
                  for (final c in [Ds.teal, Ds.tealDeep, Ds.pale, Ds.soft, Ds.line, Ds.ink, Ds.muted, Ds.good, Ds.warn, Ds.bad])
                    Container(width: 34, height: 34, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(10), border: Border.all(color: Ds.line))),
                ]),
              ]),
            ),
            const SizedBox(height: 14),
            DsCard(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('حالة التحميل', style: Ds.h3),
              const SizedBox(height: 12),
              const DsLoading(lines: 3),
            ])),
            const SizedBox(height: 14),
            DsCard(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const DsHead(icon: Icons.cloud_off_outlined, tint: Color(0xFFB91C1C), title: 'تعذّر قراءة أفواجك', subtitle: 'تأكد من الاتصال ثم أعد المحاولة'),
              const SizedBox(height: 14),
              DsPrimary(label: 'أعد المحاولة', onPressed: () {}, icon: Icons.refresh),
            ])),
          ]),
        );

    await t.pumpWidget(host(sheet()));
    await t.pump(const Duration(milliseconds: 300));
    await shot(t, 'ds1_light');

    // The app flips dark mode through this same pair: the notifier, then a
    // rebuild of every element, so nothing keeps a colour from the other mode.
    darkMode.value = true;
    await t.pumpWidget(host(sheet()));
    await t.pump(const Duration(milliseconds: 300));
    await t.pump(const Duration(milliseconds: 300));
    await shot(t, 'ds2_dark');
    darkMode.value = false;
  });
}
