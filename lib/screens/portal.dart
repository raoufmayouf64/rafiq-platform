import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../calc.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'research_mgmt.dart' show softCard, statusPill, fmtDueShort;

/// Reads the PII-free projection written by the teacher. Only `get` is allowed
/// by the security rules, so a student can fetch exactly one record.
abstract class PortalSource {
  Future<PortalData?> fetch(String code, String regNo);

  /// Current portal code of the teacher the student picked at sign-up.
  Future<String> codeFor(String tid) async => tid;
}

class FirestorePortalSource extends PortalSource {
  @override
  Future<String> codeFor(String tid) async {
    final d = await FirebaseFirestore.instance.collection('catalog').doc(tid).get();
    return (d.data()?['code'] ?? '').toString();
  }

  @override
  Future<PortalData?> fetch(String code, String regNo) async {
    final db = FirebaseFirestore.instance;
    final portal = db.collection('portals').doc(code.trim());
    final key = Student.regKeyOf(regNo);
    // First claim: bind this account to its bac number in this course. The
    // rules make the claim create-only, so a second account is refused.
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      try {
        await portal.collection('claims').doc(key).set({'uid': user.uid, 'name': user.displayName ?? ''});
      } on FirebaseException catch (_) {
        // Already claimed (maybe by this account): the read below decides.
      }
    }
    final DocumentSnapshot<Map<String, dynamic>> rec;
    try {
      rec = await portal.collection('records').doc(key).get();
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        throw const PortalDenied();
      }
      rethrow;
    }
    if (!rec.exists) return null;
    final head = await db.collection('portals').doc(code.trim()).get();
    return PortalData(
      course: (head.data()?['courseName'] ?? '').toString(),
      announcements: ((head.data()?['announcements'] as List?) ?? const [])
          .map((e) => Announcement.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList(),
      record: rec.data()!,
    );
  }
}

class PortalDenied implements Exception {
  const PortalDenied();
}

class PortalData {
  final String course;
  final List<Announcement> announcements;
  final Map<String, dynamic> record;
  const PortalData({required this.course, required this.announcements, required this.record});
}

class StudentPortalScreen extends StatefulWidget {
  final PortalSource source;
  final Future<void> Function()? onSignOut;
  final PortalData? preview;

  /// Registration key of the signed-in student account. When set, the student
  /// only types the course code.
  final String? regNo;

  /// Teacher chosen at sign-up. When set, no code is typed.
  final String? tid;
  const StudentPortalScreen({super.key, required this.source, this.onSignOut, this.preview, this.regNo, this.tid});

  @override
  State<StudentPortalScreen> createState() => _StudentPortalScreenState();
}

class _StudentPortalScreenState extends State<StudentPortalScreen> {
  final code = TextEditingController();
  final reg = TextEditingController();
  bool loading = false;
  String? error;
  PortalData? data;

  @override
  void initState() {
    super.initState();
    data = widget.preview;
  }

  Future<void> _go() async {
    final regValue = widget.regNo ?? reg.text;
    var codeValue = code.text;
    if (widget.tid != null) {
      try {
        codeValue = await widget.source.codeFor(widget.tid!);
      } catch (_) {
        codeValue = '';
      }
    }
    if (codeValue.trim().isEmpty || regValue.trim().isEmpty) {
      setState(() => error = 'أدخل رمز المقياس${widget.regNo == null ? ' ورقم التسجيل' : ''}');
      return;
    }
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final d = await widget.source.fetch(codeValue, regValue);
      setState(() {
        data = d;
        if (d == null) error = 'لم نجد هذا الرقم. تحقق من الرمز ورقم التسجيل.';
      });
    } on PortalDenied {
      setState(() => error = 'تعذر ربط حسابك. تأكد أن المقياس والتخصص والسنة والفوج في حسابك تطابق سجل الأستاذ، أو أن رقمك غير مرتبط بحساب آخر (اطلب من الأستاذ إعادة التعيين).');
    } catch (_) {
      setState(() => error = 'تعذر الاتصال أو الرمز غير صحيح.');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('بوابة الطالب'),
        actions: [
          if (widget.onSignOut != null)
            IconButton(icon: const Icon(Icons.logout), onPressed: widget.onSignOut),
        ],
      ),
      body: data == null ? _form() : _view(data!),
    );
  }

  Widget _form() => ListView(padding: const EdgeInsets.all(16), children: [
        const SizedBox(height: 12),
        const Text('اعرف حضورك ونقاطك', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        Text(widget.tid == null ? 'أدخل الرمز الذي أعطاك إياه الأستاذ ورقم تسجيلك.' : 'نتائج المقياس الذي اخترته عند التسجيل، مرتبطة برقم تسجيلك.', style: TextStyle(color: AppColors.muted)),
        const SizedBox(height: 16),
        if (widget.tid == null) TextField(controller: code, decoration: const InputDecoration(labelText: 'رمز المقياس')),
        if (widget.regNo == null) ...[
          const SizedBox(height: 10),
          TextField(
            controller: reg,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'رقم التسجيل'),
          ),
        ],
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(error!, style: const TextStyle(color: AppColors.bad)),
          ),
        const SizedBox(height: 16),
        FilledButton(onPressed: loading ? null : _go, child: Text(loading ? '...' : 'عرض نتائجي')),
      ]);

  Widget _view(PortalData d) {
    final r = d.record;
    double? n(String k) => (r[k] as num?)?.toDouble();
    final rate = n('attendanceRate');
    final avg = n('average');
    final sessions = Map<String, dynamic>.from(r['sessions'] ?? {});
    final keys = sessions.keys.toList()..sort((a, b) => int.parse(a).compareTo(int.parse(b)));
    final label = Calc.statusLabel(avg);
    Widget gradeRow(String k, double? v) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(children: [
            Expanded(child: Text(k)),
            Text(Calc.fmt(v), style: numStyle(size: 15, weight: FontWeight.w700)),
          ]),
        );
    return ListView(padding: const EdgeInsets.all(14), children: [
      Text('${r['firstName'] ?? ''}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
      Text([d.course, '${r['group'] ?? ''}'].where((e) => e.isNotEmpty).join(' · '),
          style: const TextStyle(color: AppColors.muted)),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(child: Kpi(label: 'نسبة حضورك', value: rate == null ? '—' : '${(rate * 100).round()}%', icon: Icons.fact_check_outlined)),
        const SizedBox(width: 10),
        Expanded(child: Kpi(label: 'معدلك', value: Calc.fmt(avg), icon: Icons.grade_outlined)),
      ]),
      const SizedBox(height: 4),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Text('الوضعية: $label',
              style: TextStyle(color: statusColor(label), fontWeight: FontWeight.w700)),
        ),
      ),
      if (r['researchInfo'] != null)
        Builder(builder: (_) {
          final info = Map<String, dynamic>.from(r['researchInfo'] as Map);
          final st = ResStatusX.parse((info['status'] ?? '').toString());
          final mark = (info['mark'] as num?)?.toDouble();
          final due = (info['due'] ?? '').toString();
          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: softCard(radius: 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (info['notified'] == true || mark != null)
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(children: [
                    const Icon(Icons.notifications_active_outlined, size: 16, color: AppColors.primary),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(mark != null ? 'أدخل لك الأستاذ علامة بحثك' : 'أرسل لك الأستاذ عنوان بحثك',
                          style: const TextStyle(color: AppColors.primary, fontSize: 12.5, fontWeight: FontWeight.w600)),
                    ),
                  ]),
                ),
              const Text('بحثك',
                  style: TextStyle(color: AppColors.muted, fontSize: 12.5, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              Text('${info['title'] ?? ''}',
                  style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              Row(children: [
                statusPill(st),
                const SizedBox(width: 10),
                if (due.isNotEmpty)
                  Text('التسليم: ${fmtDueShort(due)}',
                      style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
                const Spacer(),
                if (mark != null)
                  Text('${mark == mark.roundToDouble() ? mark.toInt() : mark.toStringAsFixed(2)} من 6',
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.primary)),
              ]),
            ]),
          );
        }),
      Panel(
        title: 'النقاط',
        child: Column(children: [
          gradeRow('البحوث', n('research')),
          gradeRow('الامتحان 1', n('exam1')),
          gradeRow('الامتحان 2', n('exam2')),
          gradeRow('المشاركة', n('participation')),
          gradeRow('الحضور', n('attendancePoints')),
        ]),
      ),
      Panel(
        title: 'حصصك',
        child: Wrap(spacing: 8, runSpacing: 8, children: [
          for (final k in keys)
            Builder(builder: (_) {
              final st = AttStatusX.parse(sessions[k] as String?);
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  border: Border.all(color: AppColors.border),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text('ح$k ${st.label}',
                    style: TextStyle(color: statusColor(st.label), fontSize: 13)),
              );
            }),
        ]),
      ),
      Panel(
        title: 'الإعلانات',
        child: d.announcements.isEmpty
            ? const Text('لا توجد إعلانات', style: TextStyle(color: AppColors.muted))
            : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                for (final a in d.announcements.take(5))
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(a.text),
                      Text(a.date, style: numStyle(size: 12, color: AppColors.muted)),
                    ]),
                  ),
              ]),
      ),
      if (widget.preview == null)
        TextButton(onPressed: () => setState(() => data = null), child: const Text('بحث آخر')),
    ]);
  }
}
