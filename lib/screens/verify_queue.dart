import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../models.dart';
import '../theme.dart';
import 'research_mgmt.dart' show softCard;

/// Teacher side of the student-card check: what is waiting for a decision.
/// Read-only on purpose: the platform's managers accept or reject cards in the
/// admin app, and a teacher sees the queue so he knows who is coming.
class VerifyQueueScreen extends StatefulWidget {
  const VerifyQueueScreen({super.key});
  @override
  State<VerifyQueueScreen> createState() => _VerifyQueueScreenState();
}

class _VerifyQueueScreenState extends State<VerifyQueueScreen> {
  Future<List<PendingVerification>>? future;

  void _load() {
    final f = context.read<AppState>().store.listVerifications();
    setState(() {
      future = f;
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    future ??= context.read<AppState>().store.listVerifications();
  }

  Widget _photo(String b64) {
    Uint8List bytes;
    try {
      bytes = base64Decode(b64);
    } catch (_) {
      return Container(
        height: 120,
        alignment: Alignment.center,
        color: AppColors.soft,
        child: Text('تعذر عرض الصورة', style: TextStyle(color: AppColors.muted)),
      );
    }
    return GestureDetector(
      onTap: () => showDialog(
        context: context,
        builder: (c) => Dialog(
          child: InteractiveViewer(
            maxScale: 4,
            child: Image.memory(bytes, fit: BoxFit.contain),
          ),
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image.memory(bytes, height: 210, width: double.infinity, fit: BoxFit.contain),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('توثيق الطلبة'), actions: [
        IconButton(tooltip: 'تحديث', icon: const Icon(Icons.refresh), onPressed: _load),
      ]),
      body: FutureBuilder<List<PendingVerification>>(
        future: future,
        builder: (c, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return const _Note('تعذر تحميل الطلبات. تحقق من الاتصال ثم اضغط تحديث.');
          }
          final list = snap.data ?? const <PendingVerification>[];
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
                    'البطاقات تُقبل أو تُرفض من إدارة المنصة. هذه القائمة للعرض فقط.',
                    style: TextStyle(color: AppColors.primary, fontSize: 13, height: 1.4),
                  ),
                ),
              ]),
            ),
            if (list.isEmpty) const _Note('لا توجد بطاقات في الانتظار.'),
            for (final v in list)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(14),
                decoration: softCard(radius: 16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(v.name.isEmpty ? 'طالب' : v.name,
                      style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text(
                    [
                      if (v.specialty.trim().isNotEmpty) v.specialty.trim(),
                      if (v.year.trim().isNotEmpty) v.year.trim(),
                      if (v.group.trim().isNotEmpty)
                        (RegExp(r'^[0-9٠-٩]+$').hasMatch(v.group.trim()) ? 'فوج ${v.group.trim()}' : v.group.trim()),
                    ].join(' · '),
                    style: TextStyle(color: AppColors.muted, fontSize: 13),
                  ),
                  const SizedBox(height: 10),
                  _photo(v.imageB64),
                  const SizedBox(height: 4),
                  Text('اضغط الصورة لتكبيرها', style: TextStyle(color: AppColors.muted, fontSize: 11.5)),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(color: AppColors.warn.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.hourglass_top_rounded, size: 15, color: AppColors.warn),
                      const SizedBox(width: 6),
                      Text('بانتظار قرار الإدارة', style: TextStyle(color: AppColors.warn, fontWeight: FontWeight.w700, fontSize: 12.5)),
                    ]),
                  ),
                ]),
              ),
          ]);
        },
      ),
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
