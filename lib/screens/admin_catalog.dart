import 'package:material_ui/material_ui.dart';

import '../admin_store.dart';
import '../widgets.dart';
import '../models.dart';
import 'admin_ui.dart';

/// The catalog screen: the platform lists a teacher publishes inside, and the
/// announcement form the mockup puts at the bottom.
class AdminCatalog extends StatefulWidget {
  final AdminStore store;
  const AdminCatalog({super.key, required this.store});

  @override
  State<AdminCatalog> createState() => _AdminCatalogState();
}

class _AdminCatalogState extends State<AdminCatalog> {
  PlatformCatalog catalog = const PlatformCatalog();
  List<ModuleRow> modules = const [];
  int tab = 0;
  bool busy = false;
  bool loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final c = await widget.store.loadCatalog();
      final m = await widget.store.modules();
      if (!mounted) return;
      setState(() {
        catalog = c;
        modules = m;
        loaded = true;
      });
    } catch (_) {
      if (mounted) setState(() => loaded = true);
    }
  }

  List<String> get _values => switch (tab) { 1 => catalog.years, 2 => catalog.groups, _ => catalog.specialties };

  String get _addLabel => switch (tab) { 1 => 'إضافة سنة', 2 => 'إضافة فوج', _ => 'إضافة تخصص' };

  String get _unit => switch (tab) { 1 => 'سنة', 2 => 'فوج', _ => 'تخصص' };

  /// The published modules that use this value, and what they spread over.
  List<ModuleRow> _using(String value) {
    final v = Student.normKey(value);
    return [
      for (final m in modules)
        if (switch (tab) {
          1 => Student.normKey(m.year) == v,
          2 => m.groups.any((g) => Student.normKey(g) == v),
          _ => Student.normKey(m.specialty) == v,
        })
          m
    ];
  }

  int _count(String value) => _using(value).length;

  Future<void> _save(List<String> next) async {
    setState(() => busy = true);
    try {
      final c = PlatformCatalog(
        specialties: tab == 0 ? next : catalog.specialties,
        years: tab == 1 ? next : catalog.years,
        groups: tab == 2 ? next : catalog.groups,
      );
      await widget.store.saveCatalog(c);
      await _load();
      if (mounted) toast(context, 'تم الحفظ');
    } catch (_) {
      if (mounted) toast(context, 'تعذر الحفظ. تحقق من الاتصال ثم أعد المحاولة.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _add() async {
    final v = await askValue(context, _addLabel);
    if (v == null) return;
    final next = [..._values];
    if (next.any((e) => Student.normKey(e) == Student.normKey(v))) {
      if (mounted) toast(context, 'هذه القيمة موجودة أصلا.');
      return;
    }
    await _save([...next, v]);
  }

  Future<void> _edit(String value) async {
    final v = await askValue(context, 'تعديل $_unit', initial: value);
    if (v == null || v == value) return;
    await _save([for (final e in _values) if (e == value) v else e]);
  }

  Future<void> _remove(String value) async {
    final used = _count(value);
    final msg = used == 0
        ? 'حذف "$value" من القائمة؟'
        : 'حذف "$value" من القائمة؟ $used مقياس منشور يستعملها، ولن يستطيع صاحبه نشرها من جديد.';
    if (!await confirmDialog(context, msg, ok: 'حذف', danger: true)) return;
    await _save([for (final e in _values) if (e != value) e]);
  }

  void _rowSheet(String value) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            const SizedBox(height: 14),
            AdminOutlineButton(
              label: 'تعديل الاسم',
              onPressed: () {
                Navigator.of(c).pop();
                _edit(value);
              },
            ),
            const SizedBox(height: 10),
            AdminQuietButton(
              label: 'حذف من القائمة',
              onPressed: () {
                Navigator.of(c).pop();
                _remove(value);
              },
            ),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final values = _values;
    return RefreshIndicator(
      onRefresh: _load,
      child: Stack(children: [
        const AdminHeader(title: 'الكتالوج', subtitle: 'التخصصات والسنوات والأفواج', initial: 'ن', height: 132),
        ListView(
          padding: EdgeInsets.zero,
          children: [
            const SizedBox(height: 150),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: AdminTabs(
                labels: const ['التخصصات', 'السنوات', 'الأفواج'],
                index: tab,
                onTap: (i) => setState(() => tab = i),
              ),
            ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: AdminCard(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                child: !loaded
                    ? const Padding(
                        padding: EdgeInsets.symmetric(vertical: 20),
                        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
                      )
                    : values.isEmpty
                        ? Padding(
                            padding: const EdgeInsets.symmetric(vertical: 18),
                            child: Text('لا توجد $_unit مضافة بعد.', style: const TextStyle(fontSize: 13, color: AdminColors.muted)),
                          )
                        : Column(
                            children: [
                              for (var i = 0; i < values.length; i++) ...[
                                if (i > 0) const Divider(height: 1, color: AdminColors.line),
                                _row(values[i]),
                              ],
                            ],
                          ),
              ),
            ),
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: AdminPrimaryButton(label: _addLabel, icon: Icons.add, height: 50, onPressed: busy ? null : _add),
            ),
            const SizedBox(height: 22),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: AdminSection(title: 'إعلان لكل المنصة'),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: AdminCard(
                padding: const EdgeInsets.all(14),
                child: NoticeComposer(store: widget.store),
              ),
            ),
            const SizedBox(height: 26),
          ],
        ),
      ]),
    );
  }

  Widget _row(String value) {
    final used = _using(value);
    final years = {for (final m in used) Student.normKey(m.year)};
    final specs = {for (final m in used) Student.normKey(m.specialty)};
    final groups = {for (final m in used) ...m.groups.map(Student.normKey)};
    final parts = <String>[
      if (used.isEmpty) 'جديد · بلا مقاييس' else '${used.length} مقاييس',
      if (used.isNotEmpty && tab == 0) '${years.length} سنوات',
      if (used.isNotEmpty && tab == 1) '${specs.length} تخصصات',
      if (used.isNotEmpty && tab != 2) '${groups.length} أفواج',
    ];
    return AdminCatalogRow(
      title: value,
      subtitle: parts.join(' · '),
      initial: value,
      warn: used.isEmpty,
      onTap: () => _rowSheet(value),
    );
  }
}
