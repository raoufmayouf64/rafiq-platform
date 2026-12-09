import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'research_mgmt.dart' show softCard;

/// Teacher side of the student-card check: the queue of photos waiting for a
/// decision. Accepting opens the student's account; rejecting sends a short
/// reason back and the student can send another photo.
class VerifyQueueScreen extends StatefulWidget {
  const VerifyQueueScreen({super.key});
  @override
  State<VerifyQueueScreen> createState() => _VerifyQueueScreenState();
}

class _VerifyQueueScreenState extends State<VerifyQueueScreen> {
  Future<List<PendingVerification>>? future;
  bool busy = false;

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

  Future<void> _accept(PendingVerification v) async {
    setState(() => busy = true);
    try {
      await context.read<AppState>().store.reviewVerification(v.uid, approve: true);
      if (mounted) toast(context, 'تم التحقق من ${v.name.isEmpty ? 'الطالب' : v.name}');
    } catch (_) {
      if (mounted) toast(context, 'تعذر القبول. تحقق من الاتصال ثم أعد المحاولة.');
    } finally {
      if (mounted) setState(() => busy = false);
      if (mounted) _load();
    }
  }

  Future<void> _reject(PendingVerification v) async {
    final reason = await _askReason(v);
    if (reason == null || !mounted) return;
    setState(() => busy = true);
    try {
      await context.read<AppState>().store.reviewVerification(v.uid, approve: false, reason: reason);
      if (mounted) toast(context, 'تم الرفض');
    } catch (_) {
      if (mounted) toast(context, 'تعذر الرفض. تحقق من الاتصال ثم أعد المحاولة.');
    } finally {
      if (mounted) setState(() => busy = false);
      if (mounted) _load();
    }
  }

  /// Optional short reason. Returns '' when sent without one, null on cancel.
  Future<String?> _askReason(PendingVerification v) {
    final ctrl = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('رفض صورة ${v.name.isEmpty ? 'الطالب' : v.name}؟'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('يستطيع الطالب إرسال صورة أخرى.', style: TextStyle(color: AppColors.muted, fontSize: 13)),
          const SizedBox(height: 12),
          TextField(
            controller: ctrl,
            maxLength: 140,
            maxLines: 2,
            textInputAction: TextInputAction.done,
            decoration: const InputDecoration(labelText: 'السبب (اختياري)', counterText: ''),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('إلغاء')),
          TextButton(
            onPressed: () => Navigator.pop(c, ctrl.text.trim()),
            child: Text('رفض', style: TextStyle(color: AppColors.bad)),
          ),
        ],
      ),
    );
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
          if (list.isEmpty) return const _Note('لا توجد بطاقات في الانتظار.');
          return ListView(padding: const EdgeInsets.all(14), children: [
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
                  Row(children: [
                    Expanded(
                      child: FilledButton(
                        onPressed: busy ? null : () => _accept(v),
                        child: const Text('قبول'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    OutlinedButton(onPressed: busy ? null : () => _reject(v), child: const Text('رفض')),
                  ]),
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
