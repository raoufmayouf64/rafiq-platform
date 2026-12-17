import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import 'research_mgmt.dart' show softCard;

/// One student card waiting for the manager's attestation.
class CardQueueItem {
  final String uid, name, regNo, specialty, year, group;
  const CardQueueItem({required this.uid, required this.name, this.regNo = '', this.specialty = '', this.year = '', this.group = ''});
}

/// One teacher sign-up waiting for the manager's approval.
class TeacherQueueItem {
  final String uid, name, email, institution;
  const TeacherQueueItem({required this.uid, required this.name, this.email = '', this.institution = ''});
}

/// The manager's queue inside the Rafiq app: the two decisions only a manager
/// can make, on one screen, in the app's own look. Shown only to accounts with
/// the manager role; teachers and students never see it.
class ManagerQueueScreen extends StatelessWidget {
  final List cards;
  final List teachers;
  final void Function(CardQueueItem)? onApproveCard;
  final void Function(CardQueueItem)? onRejectCard;
  final void Function(TeacherQueueItem)? onApproveTeacher;
  final void Function(TeacherQueueItem)? onRejectTeacher;
  final bool busy;

  const ManagerQueueScreen({
    super.key,
    this.cards = const [],
    this.teachers = const [],
    this.onApproveCard,
    this.onRejectCard,
    this.onApproveTeacher,
    this.onRejectTeacher,
    this.busy = false,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(title: const Text('إدارة المنصة')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 26),
        children: [
          Row(children: [
            Expanded(child: _tally('${cards.length}', 'بطاقة طالب', Icons.badge_outlined, AppColors.warn)),
            const SizedBox(width: 10),
            Expanded(child: _tally('${teachers.length}', 'أستاذ جديد', Icons.groups_outlined, AppColors.primary)),
          ]),
          const SizedBox(height: 18),
          _section('بطاقات الطلبة', 'تأكيد بطاقة الطالب يفتح له التطبيق', cards.length),
          if (cards.isEmpty)
            _empty('لا توجد بطاقة في الانتظار.')
          else
            for (final c in cards) _cardRow(context, c),
          const SizedBox(height: 20),
          _section('الأساتذة في الانتظار', 'الموافقة تفتح للأستاذ مساحة التدريس', teachers.length),
          if (teachers.isEmpty)
            _empty('لا يوجد أستاذ في الانتظار.')
          else
            for (final t in teachers) _teacherRow(context, t),
        ],
      ),
    );
  }

  Widget _tally(String value, String label, IconData icon, Color color) => Container(
        padding: const EdgeInsets.all(14),
        decoration: softCard(radius: 16),
        child: Row(children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, color: color, size: 21),
          ),
          const SizedBox(width: 10),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.text)),
            Text(label, style: TextStyle(fontSize: 12, color: AppColors.muted)),
          ]),
        ]),
      );

  Widget _section(String title, String sub, int n) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(children: [
          Text(title, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
          const SizedBox(width: 8),
          if (n > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
              child: Text('$n', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.primary)),
            ),
          const Spacer(),
          Flexible(child: Text(sub, textAlign: TextAlign.left, style: TextStyle(fontSize: 11.5, color: AppColors.muted))),
        ]),
      );

  Widget _empty(String text) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: softCard(radius: 16),
        child: Row(children: [
          Icon(Icons.check_circle_outline, size: 19, color: AppColors.good),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: TextStyle(fontSize: 13, color: AppColors.muted))),
        ]),
      );

  Widget _meta(String text) => Text(text, style: TextStyle(fontSize: 12.5, color: AppColors.muted, height: 1.6));

  Widget _actions({required VoidCallback? onYes, required VoidCallback? onNo}) => Row(children: [
        Expanded(
          child: FilledButton(
            onPressed: busy ? null : onYes,
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary, padding: const EdgeInsets.symmetric(vertical: 10)),
            child: const Text('قبول'),
          ),
        ),
        const SizedBox(width: 8),
        OutlinedButton(
          onPressed: busy ? null : onNo,
          style: OutlinedButton.styleFrom(foregroundColor: AppColors.bad, side: BorderSide(color: AppColors.bad.withValues(alpha: 0.4)), padding: const EdgeInsets.symmetric(vertical: 10)),
          child: const Text('رفض'),
        ),
      ]);

  Widget _avatar(String name) => Container(
        width: 42,
        height: 42,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(13)),
        child: Text(
          name.trim().isEmpty ? '؟' : name.trim().substring(0, 1),
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.primary),
        ),
      );

  Widget _cardRow(BuildContext context, CardQueueItem c) {
    final bits = [
      if (c.regNo.isNotEmpty) 'رقم التسجيل ${c.regNo}',
      if (c.specialty.isNotEmpty) c.specialty,
      if (c.year.isNotEmpty) c.year,
      if (c.group.isNotEmpty) c.group,
    ];
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(13),
      decoration: softCard(radius: 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          _avatar(c.name),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(c.name, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
              const SizedBox(height: 2),
              _meta(bits.join(' · ')),
            ]),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(color: AppColors.warn.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
            child: Text('بانتظار التأكيد', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.warn)),
          ),
        ]),
        const SizedBox(height: 11),
        _actions(onYes: onApproveCard == null ? null : () => onApproveCard!(c), onNo: onRejectCard == null ? null : () => onRejectCard!(c)),
      ]),
    );
  }

  Widget _teacherRow(BuildContext context, TeacherQueueItem t) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(13),
      decoration: softCard(radius: 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          _avatar(t.name),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t.name, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
              const SizedBox(height: 2),
              _meta([t.email, t.institution].where((e) => e.trim().isNotEmpty).join(' · ')),
            ]),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
            child: Text('حساب جديد', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.primary)),
          ),
        ]),
        const SizedBox(height: 11),
        _actions(onYes: onApproveTeacher == null ? null : () => onApproveTeacher!(t), onNo: onRejectTeacher == null ? null : () => onRejectTeacher!(t)),
      ]),
    );
  }
}
