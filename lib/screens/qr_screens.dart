import 'dart:async';

import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app_state.dart';
import '../models.dart';
import '../qr.dart';
import '../theme.dart';
import '../widgets.dart';

const int kQrSeconds = 30;

/// Teacher: shows a code that changes every 30 seconds. A student who scans it
/// in the room is marked present. Students not yet marked in this session
/// start as absent, so only those who really scan end up present.
class QrSessionScreen extends StatefulWidget {
  final Session session;

  /// The students of this session's group. Empty means the whole roster.
  final List<Student> students;
  const QrSessionScreen({super.key, required this.session, this.students = const []});
  @override
  State<QrSessionScreen> createState() => _QrSessionScreenState();
}

class _QrSessionScreenState extends State<QrSessionScreen> {
  String token = newQrToken();
  String prev = '-';
  int left = kQrSeconds;
  bool live = false;
  bool failed = false;
  Timer? timer;
  StreamSubscription<List<String>>? sub;
  final Set<String> done = {};
  late final AppState app;
  late final String code;

  @override
  void initState() {
    super.initState();
    app = context.read<AppState>();
    code = app.course.portalCode;
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  Future<void> _start() async {
    final s = app.view;
    // Unmarked students start as absent for this session. Only this
    // session's group is touched: another group's class is not his.
    final roster = widget.students.isEmpty ? s.students : widget.students;
    for (final st in roster) {
      if (s.attendance[st.id]?[widget.session.id] == null) {
        await app.store.setAttendance(st.id, widget.session.id, AttStatus.absent);
      }
    }
    await _publish();
    sub = qrBackend.checkins(code, widget.session.id).listen(_onCheckins, onError: (_) {
      if (mounted) setState(() => failed = true);
    });
    timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (left <= 1) {
        prev = token;
        token = newQrToken();
        left = kQrSeconds;
        _publish();
      } else {
        setState(() => left--);
      }
    });
  }

  Future<void> _publish() async {
    try {
      await qrBackend.publish(code, widget.session.id, token, prev).timeout(const Duration(seconds: 15));
      if (mounted) {
        setState(() {
          live = true;
          failed = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  Future<void> _onCheckins(List<String> regs) async {
    for (final r in regs) {
      if (!done.add(r)) continue;
      final key = Student.regKeyOf(r);
      for (final st in app.view.students) {
        if (st.regKey == key) {
          await app.store.setAttendance(st.id, widget.session.id, AttStatus.present);
        }
      }
    }
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    timer?.cancel();
    sub?.cancel();
    qrBackend.clear(code).catchError((_) {});
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final total = app.view.students.length;
    final present = done.length;
    return Scaffold(
      appBar: AppBar(title: Text('حضور الحصة ${widget.session.number} بالرمز')),
      body: code.isEmpty
          ? const EmptyState(icon: Icons.qr_code_2, text: 'فعّل بوابة الطلبة من الإعدادات أولاً.')
          : ListView(padding: const EdgeInsets.all(16), children: [
              Text('اعرض هذا الرمز في القاعة. يمسحه الطالب من هاتفه فيتسجل حاضراً.',
                  textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted)),
              const SizedBox(height: 14),
              Center(
                child: Container(
                  key: const ValueKey('qr-box'),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24), boxShadow: AppColors.cardShadow),
                  child: QrImageView(
                    data: qrPayload(code, widget.session.id, token),
                    size: 260,
                    backgroundColor: Colors.white,
                    eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: Color(0xFF06639E)),
                    dataModuleStyle: const QrDataModuleStyle(dataModuleShape: QrDataModuleShape.square, color: Color(0xFF0F172A)),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(value: left / kQrSeconds, minHeight: 8, color: AppColors.primary, backgroundColor: AppColors.border),
              ),
              const SizedBox(height: 6),
              Text('يتجدد بعد $left ثانية', textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted, fontSize: 13)),
              const SizedBox(height: 16),
              Panel(
                child: Row(children: [
                  Icon(Icons.how_to_reg_outlined, color: AppColors.good),
                  const SizedBox(width: 10),
                  Expanded(child: Text('حضر $present من $total', key: const ValueKey('qr-count'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
                ]),
              ),
              if (failed)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text('تعذر تحديث الرمز. تأكد من الإنترنت.', textAlign: TextAlign.center, style: TextStyle(color: AppColors.bad)),
                ),
              if (!live && !failed) const Center(child: Padding(padding: EdgeInsets.all(8), child: CircularProgressIndicator())),
              const SizedBox(height: 4),
              Text('عند الخروج من هذه الصفحة يتوقف الرمز. يمكنك تعديل أي طالب يدوياً بعد ذلك.',
                  textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted, fontSize: 12.5)),
            ]),
    );
  }
}

/// Real camera reader. Tests replace it.
Widget Function(void Function(String raw) onCode) scannerBuilder = (onCode) => MobileScanner(
      onDetect: (cap) {
        for (final b in cap.barcodes) {
          final v = b.rawValue;
          if (v != null) {
            onCode(v);
            break;
          }
        }
      },
    );

/// Student: camera view that reads the teacher's code and checks in.
class ScanScreen extends StatefulWidget {
  final String code, reg, uid;
  const ScanScreen({super.key, required this.code, required this.reg, required this.uid});
  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  bool busy = false;
  String? result; // success message
  String? error;

  Future<void> _onCode(String raw) async {
    if (busy || result != null) return;
    final p = parseQr(raw);
    if (p == null) {
      setState(() => error = 'هذا ليس رمز حضور الرفيق.');
      return;
    }
    if (p.code != widget.code) {
      setState(() => error = 'هذا الرمز لمقياس آخر.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await qrBackend.checkIn(widget.code, widget.reg, widget.uid, p.sid, p.token).timeout(const Duration(seconds: 15));
      try {
        (await SharedPreferences.getInstance()).setBool('qr_done_${widget.code}_${p.sid}', true);
      } catch (_) {}
      if (mounted) setState(() => result = 'تم تسجيل حضورك');
    } on CheckInDenied {
      final done = await _alreadyDone(p.sid);
      if (mounted) {
        setState(() {
          if (done) {
            result = 'سجلت حضورك في هذه الحصة من قبل';
          } else {
            error = 'الرمز انتهى أو غير صحيح. امسح الرمز الحالي من شاشة الأستاذ.';
          }
        });
      }
    } catch (_) {
      if (mounted) setState(() => error = 'تعذر الاتصال. تأكد من الإنترنت وأعد المحاولة.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<bool> _alreadyDone(String sid) async {
    try {
      return (await SharedPreferences.getInstance()).getBool('qr_done_${widget.code}_$sid') ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('مسح رمز الحضور')),
      body: result != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.check_circle, size: 84, color: AppColors.good),
                  const SizedBox(height: 14),
                  Text(result!, key: const ValueKey('scan-ok'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 20),
                  FilledButton(onPressed: () => Navigator.pop(context), child: const Text('تم')),
                ]),
              ),
            )
          : Column(children: [
              Expanded(child: ClipRect(child: scannerBuilder(_onCode))),
              Container(
                width: double.infinity,
                margin: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: AppColors.cardShadow,
                ),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  if (busy) const LinearProgressIndicator(),
                  Text(error ?? 'وجّه الكاميرا نحو الرمز على شاشة الأستاذ.',
                      key: const ValueKey('scan-hint'),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: error == null ? AppColors.muted : AppColors.bad, fontWeight: FontWeight.w600)),
                ]),
              ),
            ]),
    );
  }
}
