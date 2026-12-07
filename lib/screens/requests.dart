import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'research_mgmt.dart' show softCard;

/// Students who asked to see this module's results. Nothing is visible to a
/// student until the teacher approves him here.
class RequestsScreen extends StatefulWidget {
  const RequestsScreen({super.key});
  @override
  State<RequestsScreen> createState() => _RequestsScreenState();
}

class _RequestsScreenState extends State<RequestsScreen> {
  Future<List<JoinRequest>>? future;
  bool busy = false;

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

  Future<void> _approve(AppState app, JoinRequest r) async {
    setState(() => busy = true);
    try {
      await app.store.approveRequest(_code, r);
      if (mounted) toast(context, 'تمت الموافقة');
    } catch (_) {
      if (mounted) {
        toast(context, 'تعذرت الموافقة. اضغط «تحديث بوابة الطلبة» في الإعدادات ثم أعد المحاولة، وتأكد أن فوج الطالب في قائمتك يطابق فوجه.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
      _load();
    }
  }

  Future<void> _reject(AppState app, JoinRequest r) async {
    if (!await confirmDialog(context, 'رفض طلب ${r.name}؟ يستطيع الطالب أن يطلب من جديد.', ok: 'رفض', danger: true)) return;
    setState(() => busy = true);
    try {
      await app.store.rejectRequest(_code, r.uid);
    } catch (_) {
      if (mounted) toast(context, 'تعذر الرفض');
    } finally {
      if (mounted) setState(() => busy = false);
      _load();
    }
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
          if (list.isEmpty) return const _Note('لا توجد طلبات في الانتظار.');
          final ok = [for (final r in list) if (_record(app, r) != null) r];
          return ListView(padding: const EdgeInsets.all(14), children: [
            if (ok.length > 1)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: FilledButton(
                  onPressed: busy
                      ? null
                      : () async {
                          for (final r in ok) {
                            await _approve(app, r);
                          }
                        },
                  child: Text('قبول الكل (${ok.length})'),
                ),
              ),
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
        const SizedBox(height: 6),
        st == null
            ? const Text('رقم التسجيل غير موجود في قائمة طلبتك. لا يمكن قبوله.',
                style: TextStyle(color: AppColors.bad, fontSize: 13))
            : Text('في قائمتك: ${st.fullName}${st.group.isEmpty ? '' : ' · ${st.group}'}',
                style: const TextStyle(color: AppColors.good, fontSize: 13)),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            child: FilledButton(
              onPressed: (busy || st == null) ? null : () => _approve(app, r),
              child: const Text('قبول'),
            ),
          ),
          const SizedBox(width: 10),
          OutlinedButton(onPressed: busy ? null : () => _reject(app, r), child: const Text('رفض')),
        ]),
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
          child: Text(text, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted)),
        ),
      );
}
