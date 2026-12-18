import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq_app/auth_service.dart';
import 'package:rafiq_app/models.dart';
import 'package:rafiq_app/screens/portal.dart';
import 'package:rafiq_app/store.dart';
import 'screens_test.dart' show host, shot, loadFonts, seeded;

class _S extends PortalSource {
  PortalData? d;
  @override
  Future<PortalData?> fetch(String code, String regNo) async => d;
  @override
  Future<List<ModuleCard>> cards(Account a) async => const [];
}

void main() {
  testWidgets('student portal, scrolled through its sections', (t) async {
    t.view.physicalSize = const Size(1080, 2200);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    await t.runAsync(loadFonts);
    final app = (await t.runAsync(seeded))!;
    await t.runAsync(() async {
      final s = app.snap;
      await app.store.saveCourse(s.course.copyWith(
          profName: 'د. عبد الرزاق غزال',
          profTitle: 'أستاذ محاضر - قسم علوم التربية',
          profBio: 'أستاذ المنهجية ومناهج البحث، مهتم بتقويم الأعمال الموجهة وتكوين الطلبة على الكتابة الأكاديمية.',
          researches: [
        Research(
            id: 'r1',
            title: 'المنهج التجريبي في التعليم',
            group: 'فوج 1',
            studentIds: [s.students[0].id, s.students[1].id],
            due: '2026-12-20',
            status: ResStatus.inProgress,
            notified: true),
      ]));
      await Future<void>.delayed(const Duration(milliseconds: 20));
    });
    final snap = app.snap;
    final rec = portalRecord(snap, snap.students[0]);
    final src = _S()..d = PortalData(course: 'مدخل الى علم المكتبات', announcements: const [
      Announcement('تأجيل حصة الأحد إلى الاثنين على الساعة 10:00.', '2026-12-16'),
      Announcement('آخر أجل لإيداع البحث: الخميس 20 ديسمبر قبل منتصف الليل.', '2026-12-12'),
      Announcement('الامتحان الأول يوم 5 جانفي في القاعة 7.', '2026-12-02'),
    ], record: rec);
    await t.pumpWidget(host(StudentPortalScreen(source: src, regNo: snap.students[0].regNo, code: 'c1')));
    await t.pump(const Duration(milliseconds: 600));
    await t.pump(const Duration(milliseconds: 600));
    await t.drag(find.byType(Scrollable).first, const Offset(0, -560));
    await t.pump(const Duration(milliseconds: 400));
    await shot(t, 's2_portal_points');
    await t.drag(find.byType(Scrollable).first, const Offset(0, 430));
    await t.pump(const Duration(milliseconds: 400));
    await shot(t, 's4_portal_prof');
    await t.drag(find.byType(Scrollable).first, const Offset(0, -820));
    await t.pump(const Duration(milliseconds: 400));
    await shot(t, 's3_portal_research');
    await t.drag(find.byType(Scrollable).first, const Offset(0, -620));
    await t.pump(const Duration(milliseconds: 400));
    await shot(t, 's5_portal_points_sessions');
    await t.drag(find.byType(Scrollable).first, const Offset(0, -620));
    await t.pump(const Duration(milliseconds: 400));
    await shot(t, 's6_portal_announcements');
  });
}
