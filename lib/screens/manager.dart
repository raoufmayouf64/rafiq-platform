import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import '../data/sb.dart';
import '../data/supabase_reports.dart';

import '../models.dart';
import '../store.dart';
import '../reports.dart';
import '../design_system.dart';
import '../theme.dart';
import '../widgets.dart';
import '../failure_text.dart';
import 'more.dart';
import 'reports_screen.dart';
import 'structure_admin.dart';
import 'research_mgmt.dart' show softCard;

/// One student card waiting for the manager's attestation.

/// A failed write, described for what it was. The database refusing a row and
/// a phone with no signal are not the same thing, and the screen must not send
/// him to check his connection when the server said no.
String saveFailure(Object e) => failureText(e);

class CardQueueItem {
  final String uid, name, regNo, specialty, year, group, photo;
  const CardQueueItem({
    required this.uid,
    required this.name,
    this.regNo = '',
    this.specialty = '',
    this.year = '',
    this.group = '',
    this.photo = '',
  });
}

/// One teacher sign-up waiting for the manager's approval.
class TeacherQueueItem {
  final String uid, name, email, institution;
  const TeacherQueueItem({required this.uid, required this.name, this.email = '', this.institution = ''});
}

/// The manager's queue as pixels: the two decisions only a manager can make,
/// on one screen, in the app's own look. Shown only to accounts with the
/// manager role; teachers and students never see it.
/// The manager's sheet, in the same language as the teacher's and the
/// student's: a drawer that names the sections, not a row of icons that has to
/// be guessed at. Every action the manager had is here.
class ManagerDrawer extends StatelessWidget {
  final VoidCallback? onStructure;
  final VoidCallback? onCards;
  final VoidCallback? onTeachers;
  final VoidCallback? onReports;
  final VoidCallback? onRefresh;
  final VoidCallback? onSettings;
  final Future<void> Function()? onSignOut;
  final bool signingOut;
  final int unreadReports;
  /// How many people are actually waiting in each queue. The drawer says it
  /// before it is tapped, so an entry that has nothing behind it cannot look
  /// broken when it is.
  final int cardsCount;
  final int teachersCount;
  const ManagerDrawer({
    super.key,
    this.onStructure,
    this.onCards,
    this.onTeachers,
    this.onReports,
    this.onRefresh,
    this.onSettings,
    this.onSignOut,
    this.signingOut = false,
    this.unreadReports = 0,
    this.cardsCount = 0,
    this.teachersCount = 0,
  });

  @override
  Widget build(BuildContext context) {
    void go(VoidCallback f) {
      Navigator.pop(context);
      f();
    }

    return Drawer(
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.horizontal(left: Radius.circular(24))),
      child: SafeArea(
        child: Column(children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Align(
                alignment: AlignmentDirectional.topStart,
                child: Image.asset('assets/logo.png', height: 56, fit: BoxFit.contain),
              ),
              const SizedBox(height: 14),
              Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Flexible(
                  child: Text('إدارة المنصة',
                      style: TextStyle(
                          fontFamily: Ds.fontFamily,
                          fontSize: 18,
                          height: 1.3,
                          fontWeight: FontWeight.w800,
                          color: Ds.ink)),
                ),
                const SizedBox(width: 8),
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
                    decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.10),
                        borderRadius: const BorderRadius.all(Ds.rPill)),
                    child: Text('مدير',
                        style: TextStyle(
                            fontFamily: Ds.fontFamily,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.primary)),
                  ),
                ),
              ]),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Container(height: 1, color: Ds.line),
          ),
          Expanded(
            child: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 8),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (onStructure != null)
                    DrawerTile(
                      icon: Icons.account_balance_outlined,
                      label: 'هيكل الجامعة',
                      divider: true,
                      onTap: () => go(onStructure!),
                    ),
                  if (onTeachers != null)
                    DrawerTile(
                      icon: Icons.groups_outlined,
                      label: 'الأساتذة',
                      hint: teachersCount > 0 ? '$teachersCount في الانتظار' : 'ما كاينش في الانتظار',
                      divider: true,
                      onTap: () => go(onTeachers!),
                    ),
                  if (onCards != null)
                    DrawerTile(
                      icon: Icons.badge_outlined,
                      label: 'الطلبة',
                      hint: cardsCount > 0 ? '$cardsCount في الانتظار' : 'ما كاينش في الانتظار',
                      divider: true,
                      onTap: () => go(onCards!),
                    ),
                  if (onReports != null)
                    DrawerTile(
                      icon: Icons.report_outlined,
                      label: 'عندي مشكل',
                      hint: unreadReports > 0 ? '$unreadReports غير مقروء' : null,
                      divider: true,
                      onTap: () => go(onReports!),
                    ),
                  if (onRefresh != null)
                    DrawerTile(
                      icon: Icons.refresh,
                      label: 'تحديث',
                      divider: true,
                      onTap: () => go(onRefresh!),
                    ),
                  if (onSettings != null)
                    DrawerTile(
                      icon: Icons.settings_outlined,
                      label: 'الإعدادات',
                      divider: true,
                      onTap: () => go(onSettings!),
                    ),
                  if (onSignOut != null)
                    DrawerTile(
                      icon: Icons.logout,
                      label: 'تسجيل الخروج',
                      tone: AppColors.bad,
                      onTap: signingOut ? () => Navigator.pop(context) : () => go(() => onSignOut!()),
                    ),
                ]),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

class ManagerQueueScreen extends StatefulWidget {
  final List<CardQueueItem> cards;
  final List<TeacherQueueItem> teachers;
  final void Function(CardQueueItem)? onApproveCard;
  final void Function(CardQueueItem)? onRejectCard;
  final void Function(TeacherQueueItem)? onApproveTeacher;
  final void Function(TeacherQueueItem)? onRejectTeacher;
  final bool busy;
  final String? error;
  final bool loading;
  final Future<void> Function()? onRefresh;
  final Future<void> Function()? onSignOut;
  final bool signingOut;
  final VoidCallback? onTeach;
  /// Reports people sent from «عندي مشكل», and how many are still unread.
  final int unreadReports;
  final VoidCallback? onOpenReports;

  const ManagerQueueScreen({
    super.key,
    this.cards = const [],
    this.teachers = const [],
    this.onApproveCard,
    this.onRejectCard,
    this.onApproveTeacher,
    this.onRejectTeacher,
    this.busy = false,
    this.error,
    this.loading = false,
    this.onRefresh,
    this.onSignOut,
    this.signingOut = false,
    this.onTeach,
    this.unreadReports = 0,
    this.onOpenReports,
  });

  @override
  State<ManagerQueueScreen> createState() => _ManagerQueueScreenState();
}

class _ManagerQueueScreenState extends State<ManagerQueueScreen> {
  /// The two queues sit in one scroll view; the drawer points at them instead
  /// of at a tab that would only repeat the same list.
  final _cardsKey = GlobalKey();
  final _teachersKey = GlobalKey();

  /// An empty queue used to be a silent no-op: the entry closed the drawer and
  /// scrolled to a section with nothing in it, which reads as a dead button.
  /// Now the drawer says the count, and a tap on an empty queue says so.
  Future<void> _openQueue(GlobalKey key, int count, String empty) async {
    if (count == 0) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(empty)));
      return;
    }
    final c = key.currentContext;
    if (c == null) return;
    await Scrollable.ensureVisible(c,
        duration: const Duration(milliseconds: 260), alignment: 0.05);
  }

  List<CardQueueItem> get cards => widget.cards;
  List<TeacherQueueItem> get teachers => widget.teachers;
  void Function(CardQueueItem)? get onApproveCard => widget.onApproveCard;
  void Function(CardQueueItem)? get onRejectCard => widget.onRejectCard;
  void Function(TeacherQueueItem)? get onApproveTeacher => widget.onApproveTeacher;
  void Function(TeacherQueueItem)? get onRejectTeacher => widget.onRejectTeacher;
  bool get busy => widget.busy;
  String? get error => widget.error;
  bool get loading => widget.loading;
  Future<void> Function()? get onRefresh => widget.onRefresh;
  Future<void> Function()? get onSignOut => widget.onSignOut;
  bool get signingOut => widget.signingOut;
  int get unreadReports => widget.unreadReports;
  VoidCallback? get onOpenReports => widget.onOpenReports;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      drawer: ManagerDrawer(
        onStructure: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const StructureAdminScreen())),
        onCards: () => _openQueue(_cardsKey, cards.length, 'ما كاينش بطاقات طلبة في الانتظار الآن.'),
        onTeachers: () => _openQueue(_teachersKey, teachers.length, 'ما كاينش أساتذة في الانتظار الآن.'),
        cardsCount: cards.length,
        teachersCount: teachers.length,
        onReports: onOpenReports,
        onRefresh: onRefresh,
        onSettings: () => pushApp(context, SettingsScreen(onSignOut: onSignOut)),
        onSignOut: onSignOut,
        signingOut: signingOut,
        unreadReports: unreadReports,
      ),
      appBar: AppBar(title: const Text('إدارة المنصة')),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 26),
              children: [
                if (error != null) _errorBox(error!),
                if (onOpenReports != null) ...[
                  _reportsEntry(),
                  const SizedBox(height: 12),
                ],
                Row(children: [
                  Expanded(child: _tally('${cards.length}', 'بطاقة طالب', Icons.badge_outlined, AppColors.warn)),
                  const SizedBox(width: 10),
                  Expanded(child: _tally('${teachers.length}', 'أستاذ جديد', Icons.groups_outlined, AppColors.primary)),
                ]),
                const SizedBox(height: 18),
                KeyedSubtree(
                  key: _cardsKey,
                  child: _section('بطاقات الطلبة', 'تأكيد بطاقة الطالب يفتح له التطبيق', cards.length),
                ),
                if (cards.isEmpty)
                  _empty('لا توجد بطاقة في الانتظار.')
                else
                  for (final c in cards) _cardRow(context, c),
                const SizedBox(height: 20),
                KeyedSubtree(
                  key: _teachersKey,
                  child: _section('الأساتذة في الانتظار', 'الموافقة تفتح للأستاذ مساحة التدريس', teachers.length),
                ),
                if (teachers.isEmpty)
                  _empty('لا يوجد أستاذ في الانتظار.')
                else
                  for (final t in teachers) _teacherRow(context, t),
              ],
            ),
    );
  }

  Widget _errorBox(String text) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.bad.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.bad.withValues(alpha: 0.3)),
        ),
        child: Row(children: [
          Icon(Icons.error_outline, size: 19, color: AppColors.bad),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: TextStyle(fontSize: 12.5, color: AppColors.bad))),
        ]),
      );

  Widget _tally(String value, String label, IconData icon, Color color) => Container(
        padding: const EdgeInsets.all(14),
        decoration: softCard(),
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

  /// The way into the messages: what people reported, and how many are new.
  Widget _reportsEntry() => Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onOpenReports,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: softCard(),
            child: Row(children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12)),
                child: Icon(Icons.forum_outlined, color: AppColors.primary, size: 21),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('الرسائل',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                  Text('ما يرسله الأساتذة والطلبة من «عندي مشكل»',
                      style: TextStyle(fontSize: 12, color: AppColors.muted)),
                ]),
              ),
              if (unreadReports > 0)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text('$unreadReports',
                      style: TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.surface)),
                ),
              const SizedBox(width: 4),
              Icon(Icons.chevron_right, size: 20, color: AppColors.muted),
            ]),
          ),
        ),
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
        decoration: softCard(),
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
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.bad,
            side: BorderSide(color: AppColors.bad.withValues(alpha: 0.4)),
            padding: const EdgeInsets.symmetric(vertical: 10),
          ),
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

  /// The card photo the manager must look at before attesting. Tap to enlarge.
  Widget _photo(BuildContext context, CardQueueItem c) {
    Uint8List? bytes;
    if (c.photo.isNotEmpty) {
      try {
        bytes = base64Decode(c.photo);
      } catch (_) {
        bytes = null;
      }
    }
    if (bytes == null || bytes.isEmpty) return _avatar(c.name);
    return GestureDetector(
      onTap: () => showDialog<void>(
        context: context,
        builder: (d) => Dialog(
          backgroundColor: Colors.transparent,
          child: InteractiveViewer(
            child: Image.memory(bytes!, fit: BoxFit.contain),
          ),
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(13),
        child: Image.memory(bytes, width: 42, height: 42, fit: BoxFit.cover),
      ),
    );
  }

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
      decoration: softCard(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          _photo(context, c),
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
        _actions(
          onYes: onApproveCard == null ? null : () => onApproveCard!(c),
          onNo: onRejectCard == null ? null : () => onRejectCard!(c),
        ),
      ]),
    );
  }

  Widget _teacherRow(BuildContext context, TeacherQueueItem t) {
    // The mailbox already carries the university, so an empty institution adds
    // nothing; a real one is shown next to the address.
    final inst = t.institution.trim();
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(13),
      decoration: softCard(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          _avatar(t.name),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t.name.isEmpty ? 'أستاذ بلا اسم' : t.name, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
              const SizedBox(height: 2),
              _meta([t.email, inst].where((e) => e.trim().isNotEmpty).join(' · ')),
            ]),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
            child: Text('حساب جديد', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.primary)),
          ),
        ]),
        const SizedBox(height: 11),
        _actions(
          onYes: onApproveTeacher == null ? null : () => onApproveTeacher!(t),
          onNo: onRejectTeacher == null ? null : () => onRejectTeacher!(t),
        ),
      ]),
    );
  }
}

/// The live screen behind «إدارة المنصة»: reads the two real queues from the
/// store and writes the manager's decision back, so the rules on the server
/// are the only thing that decides who may attest or approve.
class ManagerScreen extends StatefulWidget {
  final DataStore store;
  final Future<void> Function()? onSignOut;
  /// His teaching side: a manager is a teacher too, and the queue must not be
  /// a door that closes behind him.
  final VoidCallback? onTeach;
  /// Replaceable in tests. In the app the reports come from Firestore.
  final ReportsSource? reports;
  const ManagerScreen({super.key, required this.store, this.onSignOut, this.onTeach, this.reports});

  @override
  State<ManagerScreen> createState() => _ManagerScreenState();
}

class _ManagerScreenState extends State<ManagerScreen> {
  List<PendingVerification> _cards = const [];
  List<PendingTeacher> _teachers = const [];
  bool _loading = true;
  bool _busy = false;
  bool _signingOut = false;
  String? _error;

  ReportsSource? _reports;
  StreamSubscription<List<ProblemReport>>? _reportsSub;
  List<ProblemReport> _messages = const [];

  @override
  void initState() {
    super.initState();
    _load();
    _watchReports();
  }

  /// The messages are a convenience on top of the queue: a store that cannot be
  /// read here leaves the entry empty instead of breaking the screen.
  void _watchReports() {
    try {
      final src = widget.reports ?? (kUseSupabase ? SupabaseReports() : FirestoreReports());
      _reports = src;
      _reportsSub = src.watch().listen(
        (list) {
          if (!mounted) return;
          setState(() => _messages = list);
        },
        onError: (_) {},
      );
    } catch (_) {
      // No store here: nothing to show.
    }
  }

  @override
  void dispose() {
    _reportsSub?.cancel();
    super.dispose();
  }

  void _openReports() {
    final src = _reports;
    if (src == null) return;
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ReportsScreen(source: src)));
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final cards = await widget.store.listVerifications();
      final teachers = await widget.store.listPendingTeachers();
      if (!mounted) return;
      setState(() {
        _cards = cards;
        _teachers = teachers;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'تعذر تحميل القوائم. تحقق من الاتصال ثم أعد المحاولة.';
        _loading = false;
      });
    }
  }

  void _say(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  /// Signing out is awaited and its failure is shown: fired without awaiting it
  /// looks like a dead button whenever Firebase refuses or the network drops.
  Future<void> _signOut() async {
    final f = widget.onSignOut;
    if (f == null || _signingOut) return;
    setState(() => _signingOut = true);
    try {
      await f();
      if (!mounted) return;
      // The app root swaps to the sign-in screen on the auth change; anything
      // pushed on top of the queue goes with the session.
      Navigator.of(context).popUntil((r) => r.isFirst);
    } catch (_) {
      if (!mounted) return;
      setState(() => _signingOut = false);
      _say('تعذر تسجيل الخروج. تحقق من الاتصال ثم أعد المحاولة.');
    }
  }

  Future<void> _reviewCard(PendingVerification v, bool approve, {String reason = ''}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.store.reviewVerification(v.uid, approve: approve, reason: reason);
      if (!mounted) return;
      setState(() {
        _cards = [
          for (final c in _cards)
            if (c.uid != v.uid) c
        ];
        _busy = false;
      });
      _say(approve ? 'تم تأكيد بطاقة ${v.name}' : 'تم رفض بطاقة ${v.name}');
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      _say(saveFailure(e));
    }
  }

  Future<void> _decideTeacher(PendingTeacher t, bool approve) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.store.decideTeacher(t.uid, approve: approve);
      if (!mounted) return;
      setState(() {
        _teachers = [
          for (final x in _teachers)
            if (x.uid != t.uid) x
        ];
        _busy = false;
      });
      _say(approve ? 'تم قبول ${t.name}' : 'تم رفض طلب ${t.name}');
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      _say(saveFailure(e));
    }
  }

  Future<String?> _askReason(String name) async {
    final c = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('رفض البطاقة'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('سيُغلق حساب $name حتى يصحح بطاقته. اكتب سبباً يظهر له (اختياري).',
              style: TextStyle(fontSize: 13, color: AppColors.muted)),
          const SizedBox(height: 10),
          TextField(
            controller: c,
            maxLength: 140,
            decoration: const InputDecoration(hintText: 'سبب الرفض'),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('إلغاء')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.bad),
            onPressed: () => Navigator.pop(d, true),
            child: const Text('رفض'),
          ),
        ],
      ),
    );
    final text = c.text.trim();
    if (ok != true) return null;
    return text;
  }

  Future<bool> _confirmTeacherReject(String name) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('رفض طلب أستاذ'),
        content: Text('سيُحذف ملف $name من المنصة، ولن يستطيع الدخول بصفته أستاذاً. يمكنه التسجيل من جديد.',
            style: const TextStyle(fontSize: 13)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('إلغاء')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.bad),
            onPressed: () => Navigator.pop(d, true),
            child: const Text('رفض الطلب'),
          ),
        ],
      ),
    );
    return ok == true;
  }

  @override
  Widget build(BuildContext context) {
    return ManagerQueueScreen(
      cards: [
        for (final v in _cards)
          CardQueueItem(
            uid: v.uid,
            name: v.name,
            regNo: v.regNo,
            specialty: v.specialty,
            year: v.year,
            group: v.group,
            photo: v.imageB64,
          )
      ],
      teachers: [
        for (final t in _teachers) TeacherQueueItem(uid: t.uid, name: t.name, email: t.email)
      ],
      loading: _loading,
      busy: _busy,
      error: _error,
      onRefresh: _load,
      onSignOut: _signOut,
      signingOut: _signingOut,
      onTeach: widget.onTeach,
      unreadReports: _messages.where((m) => !m.read).length,
      onOpenReports: _reports == null ? null : _openReports,
      onApproveCard: (c) => _reviewCard(_byUid(c.uid), true),
      onRejectCard: (c) async {
        final reason = await _askReason(c.name);
        if (reason == null) return;
        await _reviewCard(_byUid(c.uid), false, reason: reason);
      },
      onApproveTeacher: (t) => _decideTeacher(_teacherByUid(t.uid), true),
      onRejectTeacher: (t) async {
        if (!await _confirmTeacherReject(t.name)) return;
        await _decideTeacher(_teacherByUid(t.uid), false);
      },
    );
  }

  PendingVerification _byUid(String uid) => _cards.firstWhere(
        (c) => c.uid == uid,
        orElse: () => PendingVerification(uid: uid, name: ''),
      );

  PendingTeacher _teacherByUid(String uid) => _teachers.firstWhere(
        (t) => t.uid == uid,
        orElse: () => PendingTeacher(uid: uid),
      );
}
