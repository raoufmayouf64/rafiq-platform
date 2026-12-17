import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq_app/admin_store.dart';
import 'package:rafiq_app/auth_service.dart';
import 'package:rafiq_app/screens/admin.dart';
import 'package:rafiq_app/screens/admin_account.dart';
import 'package:rafiq_app/screens/admin_catalog.dart';
import 'package:rafiq_app/screens/admin_home.dart';
import 'package:rafiq_app/screens/admin_login.dart';
import 'package:rafiq_app/screens/admin_more.dart';
import 'package:rafiq_app/screens/admin_notices.dart';
import 'package:rafiq_app/screens/admin_requests.dart';
import 'package:rafiq_app/screens/admin_students.dart';
import 'package:rafiq_app/screens/admin_teachers.dart';
import 'screens_test.dart' show host, shot, loadFonts;

const _admin = Account(role: 'admin', first: 'رؤوف', last: 'معيوف');

MemoryAdminStore _store() {
  final s = MemoryAdminStore();
  s.rows.addAll(const [
    AccountRow(uid: 't1', role: 'teacher', name: 'أ. سليمان بن عمر', email: 's.benomar@univ-oran1.dz', approved: true),
    AccountRow(uid: 't2', role: 'teacher', name: 'أ. نصيرة قاسمي', email: 'n.kasmi@univ-msila.dz', approved: true),
    AccountRow(uid: 't3', role: 'teacher', name: 'أ. كمال حمزاوي', email: 'k.hamzaoui@univ-alger3.dz', approved: true, suspended: true),
    AccountRow(uid: 't4', role: 'teacher', name: 'أ. سعاد بلقاسم', email: 's.belkacem@univ-tlemcen.dz'),
    AccountRow(uid: 'a1', role: 'admin', name: 'رؤوف معيوف', email: 'raoufmayouf64@gmail.com', approved: true),
    AccountRow(uid: 's1', role: 'student', name: 'سارة حداد', email: 'sara.haddad@gmail.com', bac: '2024001', specialty: 'علم الاجتماع', year: 'ليسانس 2', group: 'فوج 1', verified: true),
    AccountRow(uid: 's2', role: 'student', name: 'أمين بن علي', email: 'amine.benali@gmail.com', bac: '2024002', specialty: 'علم الاجتماع', year: 'ليسانس 2', group: 'فوج 1', verified: true),
    AccountRow(uid: 's3', role: 'student', name: 'ليلى مراد', email: 'leila.mourad@gmail.com', bac: '2024003', specialty: 'علم الاجتماع', year: 'ليسانس 2', group: 'فوج 2', verified: true),
    AccountRow(uid: 's4', role: 'student', name: 'يوسف بلحاج', email: 'youcef.b@gmail.com', bac: '2024004', specialty: 'علوم الإعلام والاتصال', year: 'ليسانس 3', group: 'فوج 3'),
    AccountRow(uid: 's5', role: 'student', name: 'هند شرقي', email: 'hind.ch@gmail.com', bac: '2024005', specialty: 'علوم الإعلام والاتصال', year: 'ليسانس 3', group: 'فوج 3', verified: true),
    AccountRow(uid: 's6', role: 'student', name: 'بشرى سالمي', email: 'bouchra.s@gmail.com', bac: '2024006', specialty: 'علم المكتبات', year: 'ماستر 1', group: 'فوج 4', verified: true, suspended: true),
  ]);
  s.studentsByTeacher.addAll({'t1': 21, 't2': 17, 't3': 9});
  s.published.addAll(const [
    ModuleRow(module: 'منهجية البحث العلمي', specialty: 'علم الاجتماع', year: 'ليسانس 2', ownerUid: 't1', code: '8734mzds', groups: ['فوج 1', 'فوج 2']),
    ModuleRow(module: 'علم النفس الاجتماعي', specialty: 'علم الاجتماع', year: 'ليسانس 2', ownerUid: 't1', code: 'nddkp3wq', groups: ['فوج 1']),
    ModuleRow(module: 'تقنيات التحرير الصحفي', specialty: 'علوم الإعلام والاتصال', year: 'ليسانس 3', ownerUid: 't2', code: 'pq82lmzr', groups: ['فوج 3']),
    ModuleRow(module: 'إدارة المكتبات الرقمية', specialty: 'علم المكتبات', year: 'ماستر 1', ownerUid: 't3', code: 'zx41kdm9', groups: ['فوج 4']),
    ModuleRow(module: 'التحليل الإحصائي', specialty: 'علم الاجتماع', year: 'ماستر 1', ownerUid: 't2', code: 'lm93pqx2', groups: ['فوج 5']),
  ]);
  s.cards.addAll(const [
    CardRequest(uid: 's4', name: 'يوسف بلحاج', specialty: 'علوم الإعلام والاتصال', year: 'ليسانس 3', group: 'فوج 3'),
    CardRequest(uid: 's7', name: 'نور الهدى عمراني', specialty: 'علم المكتبات', year: 'ماستر 1', group: 'فوج 4'),
    CardRequest(uid: 's8', name: 'عبد الرحمان صافي', specialty: 'علم الاجتماع', year: 'ليسانس 2', group: 'فوج 2'),
  ]);
  s.joins.addAll(const [
    JoinRow(code: '8734mzds', uid: 's1', module: 'منهجية البحث العلمي', name: 'سارة حداد', bac: '2024001', specialty: 'علم الاجتماع', year: 'ليسانس 2', group: 'فوج 1'),
    JoinRow(code: 'pq82lmzr', uid: 's5', module: 'تقنيات التحرير الصحفي', name: 'هند شرقي', bac: '2024005', specialty: 'علوم الإعلام والاتصال', year: 'ليسانس 3', group: 'فوج 3'),
  ]);
  s.log.addAll([
    ActivityRow(by: 'admin1', action: 'approve', target: 'أ. نصيرة قاسمي', at: DateTime(2026, 12, 17, 18, 20)),
    ActivityRow(by: 'admin1', action: 'notice', target: 'إعلان', detail: 'تأجيل الامتحانات', at: DateTime(2026, 12, 17, 12, 5)),
    ActivityRow(by: 'admin1', action: 'suspend', target: 'أ. كمال حمزاوي', at: DateTime(2026, 12, 16, 21, 40)),
    ActivityRow(by: 'admin1', action: 'catalog', target: 'الكتالوج', detail: 'إضافة فوج 7', at: DateTime(2026, 12, 16, 9, 15)),
    ActivityRow(by: 'admin1', action: 'approve', target: 'أ. سليمان بن عمر', at: DateTime(2026, 12, 15, 17, 30)),
  ]);
  s.reportRows.addAll(const {
    '8734mzds': ModuleReport(code: '8734mzds', module: 'منهجية البحث العلمي', specialty: 'علم الاجتماع', year: 'ليسانس 2', ownerUid: 't1', students: 21, average: 12.4, attendance: 0.87),
    'pq82lmzr': ModuleReport(code: 'pq82lmzr', module: 'تقنيات التحرير الصحفي', specialty: 'علوم الإعلام والاتصال', year: 'ليسانس 3', ownerUid: 't2', students: 17, average: 13.1, attendance: 0.91),
    'zx41kdm9': ModuleReport(code: 'zx41kdm9', module: 'إدارة المكتبات الرقمية', specialty: 'علم المكتبات', year: 'ماستر 1', ownerUid: 't3', students: 9, average: 10.8, attendance: 0.74),
  });
  s.settings = const AdminSettings(registrationOpen: true, year: '2026/2027');
  s.sent.addAll([
    Notice(id: 'n1', title: 'تأجيل الامتحانات', text: 'تؤجل امتحانات السداسي إلى الأسبوع المقبل.', by: 'admin1', at: DateTime(2026, 12, 17, 12, 5)),
    Notice(id: 'n2', title: 'فتح التسجيل', text: 'التسجيل مفتوح لكل التخصصات إلى غاية 20 ديسمبر.', by: 'admin1', at: DateTime(2026, 12, 14, 9, 0)),
  ]);
  return s;
}

Future<void> _settle(WidgetTester t) async {
  await t.pump();
  await t.pump(const Duration(milliseconds: 40));
  await t.pump(const Duration(milliseconds: 40));
  await t.pump(const Duration(milliseconds: 40));
}

void main() {
  final service = AuthService(catalogLoader: () async => const []);

  testWidgets('manager screens', (t) async {
    t.view.physicalSize = const Size(1080, 2200);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    await t.runAsync(loadFonts);
    final store = _store();

    await t.pumpWidget(host(AdminHome(store: store, account: _admin)));
    await _settle(t);
    await shot(t, 'admin_01_home');

    await t.pumpWidget(host(AdminTeachers(store: store, service: service)));
    await _settle(t);
    await shot(t, 'admin_02_teachers');

    await t.pumpWidget(host(AdminStudents(store: store)));
    await _settle(t);
    await shot(t, 'admin_03_students');

    await t.pumpWidget(host(AdminCatalog(store: store)));
    await _settle(t);
    await shot(t, 'admin_04_catalog');

    await t.pumpWidget(host(AdminNotices(store: store)));
    await _settle(t);
    await shot(t, 'admin_05_notices');

    await t.pumpWidget(host(AdminRequests(store: store)));
    await _settle(t);
    await shot(t, 'admin_06_requests');

    await t.pumpWidget(host(AdminReports(store: store)));
    await _settle(t);
    await shot(t, 'admin_07_reports');

    await t.pumpWidget(host(AdminAccount(store: store, service: service, account: _admin)));
    await _settle(t);
    await shot(t, 'admin_08_account');

    await t.pumpWidget(host(AdminLoginScreen(service: service)));
    await _settle(t);
    await shot(t, 'admin_09_login');

    await t.pumpWidget(host(AdminShell(store: store, service: service, account: _admin)));
    await _settle(t);
    await shot(t, 'admin_10_shell');
  });
}
