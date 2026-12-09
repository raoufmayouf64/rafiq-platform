import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../models.dart';
import '../theme.dart';
import 'research_mgmt.dart' show softCard;

/// Students who asked to see this module's results. Read-only on purpose: the
/// platform's managers decide every request in the admin app, and a teacher
/// sees what is waiting so he knows who to expect.
class RequestsScreen extends StatefulWidget {
  const RequestsScreen({super.key});
  @override
  State<RequestsScreen> createState() => _RequestsScreenState();
}

class _RequestsScreenState extends State<RequestsScreen> {
  Future<List<JoinRequest>>? future;

  String get _code => context.read<AppState>().course.portalCode;

  void _load() {
    final code = _code;
    final f = code.isEmpty ? Future.value(const <JoinRequest>[]) : context.read<AppState>().store.listRequests(code);
    setState(() {
      future = f;
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    future ??= _initial();
  }

  Future<List<JoinRequest>> _initial() {
    final code = context.read<AppState>().course.portalCode;
    return code.isEmpty ? Future.value(const []) : context.read<AppState>().store.listRequests(code);
  }

  Student? _record(AppState app, JoinRequest r) {
    for (final s in app.students) {
      if (s.regKey == r.bac) return s;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Scaffold(
      appBar: AppBar(title: const Text('طلبات الطلبة'), actions: [
        IconButton(tooltip: 'تحديث', icon: const Icon(Icons.refresh), onPressed: _load),
      ]),
      body: FutureBuilder<List<JoinRequest>>(
        future: future,
        builder: (c, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (app.course.portalCode.isEmpty) {
            return const _Note('أنشئ رمز البوابة وانشر المقياس من الإعدادات أولاً.');
          }
          if (snap.hasError) return const _Note('تعذر تحميل الطلبات. تحقق من الاتصال ثم اضغط تحديث.');
          final list = snap.data ?? const <JoinRequest>[];
          return ListView(padding: const EdgeInsets.all(14), children: [
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(children: [
                Icon(Icons.info_outline_rounded, size: 18, color: AppColors.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'الطلبات تُقبل أو تُرفض من إدارة المنصة. هذه القائمة للعرض فقط.',
                    style: TextStyle(color: AppColors.primary, fontSize: 13, height: 1.4),
                  ),
                ),
              ]),
            ),
            if (list.isEmpty) const _Note('لا توجد طلبات في الانتظار.'),
            for (final r in list) _tile(app, r),
          ]);
        },
      ),
    );
  }

  Widget _tile(AppState app, JoinRequest r) {
    final st = _record(app, r);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: softCard(radius: 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(r.name.isEmpty ? 'طالب' : r.name, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        Text('رقم التسجيل: ${r.bac}', style: numStyle(size: 13, color: AppColors.muted)),
        if (r.specialty.trim().isNotEmpty || r.year.trim().isNotEmpty || r.group.trim().isNotEmpty) ...[
          const SizedBox(height: 4),
          Text([
            if (r.specialty.trim().isNotEmpty) r.specialty.trim(),
            if (r.year.trim().isNotEmpty) r.year.trim(),
            if (r.group.trim().isNotEmpty) (RegExp(r'^[0-9٠-٩]+$').hasMatch(r.group.trim()) ? 'فوج ${r.group.trim()}' : r.group.trim()),
          ].join(' · '), style: TextStyle(color: AppColors.muted, fontSize: 13)),
        ],
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(color: AppColors.warn.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.hourglass_top_rounded, size: 15, color: AppColors.warn),
            const SizedBox(width: 6),
            Text('بانتظار قرار الإدارة', style: TextStyle(color: AppColors.warn, fontWeight: FontWeight.w700, fontSize: 12.5)),
          ]),
        ),
        if (st != null) ...[
          const SizedBox(height: 6),
          Text('في قائمتك: ${st.fullName}${st.group.isEmpty ? '' : ' · ${st.group}'}',
              style: TextStyle(color: AppColors.good, fontSize: 13)),
        ],
      ]),
    );
  }
}

class _Note extends StatelessWidget {
  final String text;
  const _Note(this.text);
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(text, textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted)),
        ),
      );
}
