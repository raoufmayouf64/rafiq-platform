import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../auth_service.dart';
import '../brand.dart';
import '../theme.dart';
import '../verify/card_image.dart';

/// Picks a photo. True = camera, false = gallery. Null = cancelled.
typedef CardPicker = Future<Uint8List?> Function(bool camera);

Future<Uint8List?> _devicePicker(bool camera) async {
  final x = await ImagePicker().pickImage(
    source: camera ? ImageSource.camera : ImageSource.gallery,
    maxWidth: 2000,
    maxHeight: 2000,
    imageQuality: 90,
  );
  if (x == null) return null;
  return x.readAsBytes();
}

/// Students only: the account opens after this step, so it sits between the
/// sign-up and the student's home. The card is read by the administration
/// inside the manager app; nothing is sent to a third party.
class VerifyCardScreen extends StatefulWidget {
  final AuthService service;
  final String uid;
  final Account account;

  /// Test seams.
  final Stream<VerificationState>? stream;
  final Future<void> Function(Uint8List jpeg)? submit;
  final CardPicker? pick;

  const VerifyCardScreen({
    super.key,
    required this.service,
    required this.uid,
    required this.account,
    this.stream,
    this.submit,
    this.pick,
  });

  @override
  State<VerifyCardScreen> createState() => _VerifyCardScreenState();
}

class _VerifyCardScreenState extends State<VerifyCardScreen> {
  Uint8List? _photo;
  bool _busy = false;
  String? _error;

  Future<void> _choose(bool camera) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final raw = await (widget.pick ?? _devicePicker)(camera);
      if (raw == null) return;
      final jpeg = compressCard(raw);
      if (!mounted) return;
      setState(() => _photo = jpeg);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e is FormatException
          ? 'تعذر استخدام هذه الصورة. اختر صورة أخرى أو صوّر البطاقة من جديد.'
          : 'تعذر فتح الكاميرا أو الصور. تحقق من صلاحية الكاميرا ثم أعد المحاولة.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _send() async {
    final jpeg = _photo;
    if (jpeg == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final send = widget.submit ?? (Uint8List b) => widget.service.submitVerification(widget.uid, widget.account, b);
      await send(jpeg);
      if (mounted) setState(() => _photo = null);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e is FormatException
          ? 'الصورة كبيرة على الإرسال. صوّر البطاقة من مسافة أقرب.'
          : 'تعذر الإرسال. تحقق من الاتصال ثم أعد المحاولة.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _shell(List<Widget> children) => Scaffold(
        backgroundColor: AppColors.surface,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
              ),
            ),
          ),
        ),
      );

  Widget _note(String text, {bool warn = false}) => Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: (warn ? AppColors.warn : AppColors.muted).withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(text, textAlign: TextAlign.center, style: TextStyle(color: AppColors.text, height: 1.5)),
      );

  @override
  Widget build(BuildContext context) {
    final stream = widget.stream ?? widget.service.verificationStream(widget.uid);
    return StreamBuilder<VerificationState>(
      stream: stream,
      builder: (c, snap) {
        final st = snap.data ?? VerificationState.none;
        if (st.status == 'pending') return _pending();
        if (st.status == 'verified') return _verified();
        return _form(st);
      },
    );
  }

  Widget _verified() => _shell([
        const Icon(Icons.verified_user_outlined, size: 56, color: Brand.teal),
        const SizedBox(height: 14),
        const Text('تم توثيق حسابك', textAlign: TextAlign.center, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        _note('جارٍ فتح حسابك...'),
      ]);

  Widget _pending() => _shell([
        const Icon(Icons.hourglass_top_outlined, size: 56, color: Brand.teal),
        const SizedBox(height: 14),
        const Text('حسابك بانتظار التوثيق', textAlign: TextAlign.center, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        _note('وصلت صورة بطاقتك إلى إدارة المنصة. لا تُفتح لك المقاييس ولا النتائج ولا فضاء النقاش قبل أن توثّقك الإدارة.'),
        Text('الاسم: ${widget.account.first} ${widget.account.last}',
            textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted)),
        Text('التخصص: ${widget.account.specialty}', textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted)),
        const SizedBox(height: 14),
        Text('الصورة تُعرض لإدارة المنصة فقط، ولا تُرسل إلى أي طرف آخر.',
            textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted, fontSize: 12.5, height: 1.5)),
        const SizedBox(height: 10),
        TextButton(onPressed: widget.service.signOut, child: const Text('تسجيل الخروج')),
      ]);

  Widget _form(VerificationState st) {
    final photo = _photo;
    return _shell([
      const Icon(Icons.badge_outlined, size: 56, color: Brand.teal),
      const SizedBox(height: 14),
      const Text('إثبات الهوية', textAlign: TextAlign.center, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
      const SizedBox(height: 8),
      Text(
        'صوّر بطاقة الطالب الخاصة بك الآن. تراجعها إدارة المنصة وتوثّق حسابك، ثم تُفتح لك المقاييس والنتائج وفضاء النقاش.',
        textAlign: TextAlign.center,
        style: TextStyle(color: AppColors.muted, height: 1.5),
      ),
      const SizedBox(height: 14),
      if (st.status == 'rejected' && st.reason.isNotEmpty)
        _note('رُفض طلبك: ${st.reason}. يمكنك إرسال صورة أوضح.', warn: true),
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.soft,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(children: [
          _row('الاسم', '${widget.account.first} ${widget.account.last}'),
          if (widget.account.specialty.trim().isNotEmpty) _row('التخصص', widget.account.specialty),
          if (widget.account.year.trim().isNotEmpty) _row('السنة', widget.account.year),
          if (widget.account.group.trim().isNotEmpty) _row('الفوج', widget.account.group),
        ]),
      ),
      const SizedBox(height: 14),
      if (photo != null) ...[
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Image.memory(photo, height: 220, fit: BoxFit.contain),
        ),
        const SizedBox(height: 6),
        Text(cardSizeLabel(photo), textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted, fontSize: 12)),
        const SizedBox(height: 10),
        FilledButton.icon(
          onPressed: _busy ? null : _send,
          icon: const Icon(Icons.send_outlined),
          label: Text(_busy ? '...' : 'إرسال إلى الإدارة'),
        ),
        const SizedBox(height: 6),
        OutlinedButton(onPressed: _busy ? null : () => _choose(true), child: const Text('تغيير الصورة')),
      ] else ...[
        if (_error != null) _note(_error!, warn: true),
        FilledButton.icon(
          onPressed: _busy ? null : () => _choose(true),
          icon: const Icon(Icons.photo_camera_outlined),
          label: Text(_busy ? '...' : 'تصوير البطاقة'),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: _busy ? null : () => _choose(false),
          icon: const Icon(Icons.photo_library_outlined),
          label: const Text('اختيار صورة من المعرض'),
        ),
        const SizedBox(height: 14),
        Text(
          'الصورة تُعرض لإدارة المنصة فقط، ولا تُرسل إلى أي طرف آخر.',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.muted, fontSize: 12.5, height: 1.5),
        ),
      ],
      const SizedBox(height: 8),
      TextButton(onPressed: _busy ? null : widget.service.signOut, child: const Text('تسجيل الخروج')),
    ]);
  }

  Widget _row(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          SizedBox(width: 70, child: Text(k, style: TextStyle(color: AppColors.muted, fontSize: 13))),
          Expanded(child: Text(v.isEmpty ? '—' : v, style: const TextStyle(fontSize: 13.5))),
        ]),
      );
}
