import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../admin_store.dart';
import '../widgets.dart';
import 'admin_ui.dart';

/// The student cards waiting for the platform's decision. A card opens the
/// student's account or turns him down with a reason, and every decision leaves
/// a line in the activity log. Module join requests stay with the teacher.
class AdminRequests extends StatefulWidget {
  final AdminStore store;
  const AdminRequests({super.key, required this.store});

  @override
  State<AdminRequests> createState() => _AdminRequestsState();
}

class _AdminRequestsState extends State<AdminRequests> {
  List<CardRequest> cards = const [];
  bool loading = true;
  String? busyId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => loading = true);
    var c = const <CardRequest>[];
    try {
      c = await widget.store.pendingCards();
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      cards = c;
      loading = false;
    });
  }

  Future<String?> _askReason(String title) async {
    final ctrl = TextEditingController();
    final r = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('يصل السبب إلى الطالب في تطبيقه.', style: TextStyle(color: AdminColors.muted, fontSize: 13)),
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
          TextButton(onPressed: () => Navigator.pop(c, ctrl.text.trim()), child: const Text('رفض', style: TextStyle(color: AdminColors.red))),
        ],
      ),
    );
    return r;
  }

  Future<void> _decideCard(CardRequest c, {required bool approve, String reason = ''}) async {
    setState(() => busyId = c.uid);
    try {
      await widget.store.decideCard(c, approve: approve, reason: reason);
      if (mounted) toast(context, approve ? 'فُتح حساب ${c.name.isEmpty ? 'الطالب' : c.name}' : 'رُفضت البطاقة');
    } catch (_) {
      if (mounted) toast(context, 'تعذر تنفيذ القرار. تحقق من الاتصال ثم أعد المحاولة.');
    } finally {
      if (mounted) setState(() => busyId = null);
      if (mounted) await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AdminColors.bg,
        appBar: AppBar(
          backgroundColor: AdminColors.deep,
          foregroundColor: Colors.white,
          title: Text('بطاقات الطلبة${cards.isEmpty ? '' : ' (${cards.length})'}'),
          actions: [
            IconButton(tooltip: 'تحديث', icon: const Icon(Icons.refresh), onPressed: _load),
          ],
        ),
        body: loading ? const Center(child: CircularProgressIndicator()) : _cardsTab(),
      ),
    );
  }

  Widget _cardsTab() {
    if (cards.isEmpty) {
      return _empty('لا توجد بطاقات في الانتظار.', Icons.badge_outlined);
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
      children: [
        _hint('قبول البطاقة يفتح حساب الطالب. الرفض يحمل سبباً يظهر له في تطبيقه. طلبات الانضمام إلى المقاييس تبقى عند الأستاذ.'),
        for (final c in cards) _cardTile(c),
      ],
    );
  }

  Widget _hint(String text) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: AdminColors.primary.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          Icon(Icons.info_outline_rounded, size: 18, color: AdminColors.primary),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: TextStyle(color: AdminColors.primary, fontSize: 13, height: 1.4))),
        ]),
      );

  Widget _empty(String text, IconData icon) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 44, color: AdminColors.muted),
            const SizedBox(height: 10),
            Text(text, textAlign: TextAlign.center, style: TextStyle(color: AdminColors.muted)),
          ]),
        ),
      );

  Widget _photo(String b64) {
    Uint8List bytes;
    try {
      bytes = base64Decode(b64);
    } catch (_) {
      return Container(
        height: 120,
        alignment: Alignment.center,
        color: AdminColors.field,
        child: Text('تعذر عرض الصورة', style: TextStyle(color: AdminColors.muted)),
      );
    }
    return GestureDetector(
      onTap: () => showDialog(
        context: context,
        builder: (c) => Dialog(child: InteractiveViewer(maxScale: 4, child: Image.memory(bytes, fit: BoxFit.contain))),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image.memory(bytes, height: 200, width: double.infinity, fit: BoxFit.contain),
      ),
    );
  }

  Widget _cardTile(CardRequest c) {
    final busy = busyId == c.uid;
    return AdminCard(
      margin: const EdgeInsets.only(bottom: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(c.name.isEmpty ? 'طالب' : c.name, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text(
          [
            if (c.specialty.trim().isNotEmpty) c.specialty.trim(),
            if (c.year.trim().isNotEmpty) c.year.trim(),
            if (c.group.trim().isNotEmpty) (RegExp(r'^[0-9٠-٩]+$').hasMatch(c.group.trim()) ? 'فوج ${c.group.trim()}' : c.group.trim()),
          ].join(' · '),
          style: TextStyle(color: AdminColors.muted, fontSize: 13),
        ),
        const SizedBox(height: 10),
        _photo(c.imageB64),
        const SizedBox(height: 4),
        Text('اضغط الصورة لتكبيرها', style: TextStyle(color: AdminColors.muted, fontSize: 11.5)),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            child: AdminPrimaryButton(
              label: 'قبول',
              onPressed: busy ? null : () => _decideCard(c, approve: true),
            ),
          ),
          const SizedBox(width: 10),
          AdminOutlineButton(
            label: 'رفض',
            onPressed: busy
                ? null
                : () async {
                    final reason = await _askReason('رفض بطاقة ${c.name.isEmpty ? 'الطالب' : c.name}؟');
                    if (reason == null) return;
                    await _decideCard(c, approve: false, reason: reason);
                  },
          ),
        ]),
      ]),
    );
  }
}
