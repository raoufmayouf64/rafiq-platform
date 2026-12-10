import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../admin_store.dart';
import '../excel_io.dart';
import '../update_check.dart';
import '../widgets.dart';
import 'admin_ui.dart';

/// The reports screen: every module with its student count, its average and
/// its attendance, and one CSV file for the whole platform.
class AdminReports extends StatefulWidget {
  final AdminStore store;
  const AdminReports({super.key, required this.store});

  @override
  State<AdminReports> createState() => _AdminReportsState();
}

class _AdminReportsState extends State<AdminReports> {
  List<AccountRow> people = const [];
  int pendingCards = 0, pendingJoins = 0;
  List<ModuleReport> rows = const [];
  bool busy = false;
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await widget.store.reports();
      final a = await widget.store.accounts();
      var cards = 0, joins = 0;
      try {
        cards = (await widget.store.pendingCards()).length;
      } catch (_) {}
      try {
        joins = (await widget.store.pendingJoins()).length;
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        rows = r;
        people = a;
        pendingCards = cards;
        pendingJoins = joins;
        loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => loading = false);
      toast(context, 'تعذر تحميل التقارير.');
    }
  }

  Future<void> _export() async {
    if (rows.isEmpty) return toast(context, 'لا توجد بيانات للتصدير بعد.');
    setState(() => busy = true);
    try {
      final b = StringBuffer('\uFEFF');
      b.writeln('المقياس,التخصص,السنة,الطلبة,المعدل,نسبة الحضور');
      for (final r in rows) {
        b.writeln([
          _csv(r.module),
          _csv(r.specialty),
          _csv(r.year),
          '${r.students}',
          r.average == null ? '' : r.average!.toStringAsFixed(2),
          r.attendance == null ? '' : '${(r.attendance! * 100).toStringAsFixed(0)}%',
        ].join(','));
      }
      final bytes = Uint8List.fromList(utf8.encode(b.toString()));
      await shareBytes(bytes, 'rafiq-reports.csv');
    } catch (_) {
      if (mounted) toast(context, 'تعذر إنشاء الملف.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  static String _csv(String v) => v.contains(',') ? '"${v.replaceAll('"', '""')}"' : v;

  @override
  Widget build(BuildContext context) {
    final students = rows.fold<int>(0, (a, r) => a + r.students);
    final teachers = people.where((p) => p.isTeacher || p.role == 'admin').length;
    final studentsCount = people.where((p) => p.role == 'student').length;
    final pending = pendingCards + pendingJoins;
    final bySpecialty = <String, int>{};
    final byYear = <String, int>{};
    for (final p in people) {
      if (p.role != 'student') continue;
      final sp = p.specialty.trim().isEmpty ? 'غير محدد' : p.specialty.trim();
      final yr = p.year.trim().isEmpty ? 'غير محدد' : p.year.trim();
      bySpecialty[sp] = (bySpecialty[sp] ?? 0) + 1;
      byYear[yr] = (byYear[yr] ?? 0) + 1;
    }
    return Scaffold(
      backgroundColor: AdminColors.bg,
      body: Stack(children: [
        AdminHeader(
          title: 'التقارير',
          subtitle: '${rows.length} مقياس · $students طالب',
          initial: 'ت',
        ),
        Positioned(
          top: 40,
          left: 10,
          child: IconButton(
            icon: const Icon(Icons.close, color: Colors.white),
            tooltip: 'رجوع',
            onPressed: () => Navigator.of(context).maybePop(),
          ),
        ),
        ListView(
          padding: EdgeInsets.zero,
          children: [
            const SizedBox(height: 186),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (loading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 30),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else ...[
                  Row(children: [
                    Expanded(child: _Mini(value: '$teachers', label: 'أستاذ')),
                    Expanded(child: _Mini(value: '$studentsCount', label: 'طالب')),
                    Expanded(child: _Mini(value: '${rows.length}', label: 'مقياس')),
                    Expanded(child: _Mini(value: '$pending', label: 'طلب معلّق')),
                  ]),
                  const SizedBox(height: 18),
                  _Breakdown(title: 'الطلبة حسب التخصص', data: bySpecialty, empty: 'لا يوجد طالب مسجل بعد.'),
                  const SizedBox(height: 12),
                  _Breakdown(title: 'الطلبة حسب السنة', data: byYear, empty: 'لا يوجد طالب مسجل بعد.'),
                  const SizedBox(height: 22),
                  const Text('المقاييس المنشورة',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AdminColors.text)),
                  const SizedBox(height: 10),
                  if (rows.isEmpty)
                    const AdminCard(
                      child: Row(children: [
                        Icon(Icons.bar_chart_outlined, color: AdminColors.muted, size: 20),
                        SizedBox(width: 8),
                        Expanded(child: Text('لا يوجد مقياس منشور بعد.', style: TextStyle(fontSize: 13, color: AdminColors.muted))),
                      ]),
                    )
                  else
                    for (final r in rows)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: AdminCard(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(r.module.isEmpty ? 'مقياس بدون اسم' : r.module,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AdminColors.text)),
                          if ([r.specialty, r.year].any((e) => e.isNotEmpty))
                            Padding(
                              padding: const EdgeInsets.only(top: 3),
                              child: Text([r.specialty, r.year].where((e) => e.isNotEmpty).join(' · '),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 12, color: AdminColors.muted)),
                            ),
                          const SizedBox(height: 12),
                          Row(children: [
                            Expanded(child: _Mini(value: '${r.students}', label: 'طالب')),
                            Expanded(
                                child: _Mini(
                                    value: r.average == null ? '—' : r.average!.toStringAsFixed(2),
                                    label: 'المعدل')),
                            Expanded(
                                child: _Mini(
                                    value: r.attendance == null ? '—' : '${(r.attendance! * 100).toStringAsFixed(0)}%',
                                    label: 'الحضور')),
                          ]),
                        ]),
                      ),
                    ),
                ],
                const SizedBox(height: 8),
                AdminPrimaryButton(
                  label: 'تصدير CSV',
                  icon: Icons.ios_share,
                  height: 52,
                  onPressed: busy ? null : _export,
                ),
                const SizedBox(height: 8),
                const Text(
                  'الملف يحمل المقاييس ومعدلاتها؛ كشف نقاط كل طالب يبقى في تطبيق الأستاذ.',
                  style: TextStyle(fontSize: 12, color: AdminColors.muted, height: 1.5),
                ),
                const SizedBox(height: 26),
              ]),
            ),
          ],
        ),
      ]),
    );
  }
}

/// How many students fall in each specialty or year, as a small bar list.
class _Breakdown extends StatelessWidget {
  final String title, empty;
  final Map<String, int> data;
  const _Breakdown({required this.title, required this.data, required this.empty});

  @override
  Widget build(BuildContext context) {
    final entries = data.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final max = entries.isEmpty ? 1 : entries.first.value;
    return AdminCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: AdminColors.text)),
        const SizedBox(height: 10),
        if (entries.isEmpty)
          Text(empty, style: const TextStyle(fontSize: 12.5, color: AdminColors.muted))
        else
          for (final e in entries)
            Padding(
              padding: const EdgeInsets.only(bottom: 9),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(
                    child: Text(e.key,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12.5, color: AdminColors.text)),
                  ),
                  Text('${e.value}',
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AdminColors.text)),
                ]),
                const SizedBox(height: 5),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: e.value / max,
                    minHeight: 6,
                    backgroundColor: AdminColors.line,
                    valueColor: const AlwaysStoppedAnimation(AdminColors.primary),
                  ),
                ),
              ]),
            ),
      ]),
    );
  }
}

class _Mini extends StatelessWidget {
  final String value, label;
  const _Mini({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AdminColors.text)),
      const SizedBox(height: 2),
      Text(label, style: const TextStyle(fontSize: 11.5, color: AdminColors.muted)),
    ]);
  }
}

/// The managers' log: who did what, newest first.
class AdminActivity extends StatefulWidget {
  final AdminStore store;
  const AdminActivity({super.key, required this.store});

  @override
  State<AdminActivity> createState() => _AdminActivityState();
}

class _AdminActivityState extends State<AdminActivity> {
  List<ActivityRow> rows = const [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await widget.store.activity();
      if (!mounted) return;
      setState(() {
        rows = r;
        loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AdminColors.bg,
      body: RefreshIndicator(
        onRefresh: _load,
        child: Stack(children: [
          const AdminHeader(title: 'سجل النشاط', subtitle: 'ما فعله مديرو المنصة', initial: 'س'),
          Positioned(
            top: 40,
            left: 10,
            child: IconButton(
              icon: const Icon(Icons.close, color: Colors.white),
              tooltip: 'رجوع',
              onPressed: () => Navigator.of(context).maybePop(),
            ),
          ),
          ListView(
            padding: EdgeInsets.zero,
            children: [
              const SizedBox(height: 186),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(children: [
                  if (loading)
                    const Padding(padding: EdgeInsets.symmetric(vertical: 30), child: Center(child: CircularProgressIndicator()))
                  else if (rows.isEmpty)
                    const AdminCard(
                      child: Row(children: [
                        Icon(Icons.history, color: AdminColors.muted, size: 20),
                        SizedBox(width: 8),
                        Expanded(child: Text('لا يوجد نشاط مسجل بعد.', style: TextStyle(fontSize: 13, color: AdminColors.muted))),
                      ]),
                    )
                  else
                    for (final a in rows)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: AdminCard(
                          padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                          child: Row(children: [
                            AdminIconTile(icon: Icons.bolt_outlined, bg: AdminColors.tealBg, fg: AdminColors.primary, size: 38),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(a.label, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AdminColors.text)),
                                if (a.target.isNotEmpty || a.detail.isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 2),
                                    child: Text([a.target, a.detail].where((e) => e.isNotEmpty).join(' · '),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontSize: 12, color: AdminColors.muted)),
                                  ),
                              ]),
                            ),
                            if (a.at != null)
                              Text(dayLabel(a.at!),
                                  style: const TextStyle(fontSize: 11.5, color: Color(0xFF94A3B8))),
                          ]),
                        ),
                      ),
                  const SizedBox(height: 26),
                ]),
              ),
            ],
          ),
        ]),
      ),
    );
  }
}

/// Settings: registration open or closed, and the academic year.
class AdminSettingsScreen extends StatefulWidget {
  final AdminStore store;
  const AdminSettingsScreen({super.key, required this.store});

  @override
  State<AdminSettingsScreen> createState() => _AdminSettingsScreenState();
}

class _AdminSettingsScreenState extends State<AdminSettingsScreen> {
  final _year = TextEditingController();
  bool open = true;
  bool busy = false;
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _year.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final s = await widget.store.loadSettings();
    if (!mounted) return;
    setState(() {
      open = s.registrationOpen;
      _year.text = s.year.isEmpty ? '${DateTime.now().year}/${DateTime.now().year + 1}' : s.year;
      loading = false;
    });
  }

  Future<void> _save() async {
    setState(() => busy = true);
    try {
      await widget.store.saveSettings(AdminSettings(registrationOpen: open, year: _year.text.trim()));
      await widget.store.logAction(action: 'settings', detail: open ? 'التسجيل مفتوح' : 'التسجيل مغلق');
      if (mounted) toast(context, 'تم الحفظ');
    } catch (_) {
      if (mounted) toast(context, 'تعذر الحفظ. تحقق من الاتصال.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AdminColors.bg,
      body: Stack(children: [
        const AdminHeader(title: 'الإعدادات', subtitle: 'التسجيل والسنة الجامعية', initial: 'إ'),
        Positioned(
          top: 40,
          left: 10,
          child: IconButton(
            icon: const Icon(Icons.close, color: Colors.white),
            tooltip: 'رجوع',
            onPressed: () => Navigator.of(context).maybePop(),
          ),
        ),
        ListView(
          padding: EdgeInsets.zero,
          children: [
            const SizedBox(height: 186),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const AdminSection(title: 'التسجيل'),
                AdminCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Row(children: [
                      const Expanded(
                        child: Text('التسجيل مفتوح للحسابات الجديدة',
                            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AdminColors.text)),
                      ),
                      Switch(
                        value: open,
                        activeThumbColor: AdminColors.primary,
                        onChanged: loading ? null : (v) => setState(() => open = v),
                      ),
                    ]),
                    const Text(
                      'عند إغلاقه لا يستطيع أي طالب أو أستاذ إنشاء حساب جديد؛ الحسابات القائمة تعمل كالمعتاد. المنع مطبّق في قواعد قاعدة البيانات، لا في التطبيق فقط.',
                      style: TextStyle(fontSize: 12, color: AdminColors.muted, height: 1.5),
                    ),
                  ]),
                ),
                const SizedBox(height: 22),
                const AdminSection(title: 'السنة الجامعية'),
                AdminCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    AdminField(controller: _year, hint: 'مثال: 2026/2027', maxLength: 20),
                    const SizedBox(height: 10),
                    const Text('تظهر في لوحة القيادة. لا تغيّر أي بيانات.',
                        style: TextStyle(fontSize: 12, color: AdminColors.muted)),
                  ]),
                ),
                const SizedBox(height: 22),
                const AdminSection(title: 'التطبيق'),
                AdminCard(
                  child: Column(children: [
                    _kv('تطبيق الإدارة', 'الإصدار $kVersionName (بناء $kBuildNumber)'),
                    _kv('منصة الرفيق', 'rafiq-platform'),
                  ]),
                ),
                const SizedBox(height: 22),
                AdminPrimaryButton(label: 'حفظ', icon: Icons.check, height: 52, onPressed: busy ? null : _save),
                const SizedBox(height: 26),
              ]),
            ),
          ],
        ),
      ]),
    );
  }
}

Widget _kv(String k, String v) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(children: [
        Text(k, style: const TextStyle(fontSize: 13, color: AdminColors.muted)),
        const Spacer(),
        Text(v, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AdminColors.text)),
      ]),
    );
