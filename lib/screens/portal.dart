import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../auth_service.dart';
import '../calc.dart';
import '../chat.dart';
import '../models.dart';
import '../pdf_service.dart';
import '../theme.dart';
import 'notice_banner.dart';
import 'chat_screens.dart';
import 'discussion_screens.dart';
import 'more.dart' show StudentSettingsScreen;
import 'qr_screens.dart';
import '../widgets.dart';
import 'research_mgmt.dart' show softCard, kBrandGradient;

enum CardState { none, pending, approved, rejected, joined }

/// Where a student stands on one module. The teacher's record is the strongest
/// word, then his own claim (he joined with the module code the teacher shared
/// in class), then whatever request he sent before joining was immediate.
CardState cardStateOf({
  required bool hasRecord,
  required bool hasOwnClaim,
  required CardState request,
}) {
  if (hasRecord) return CardState.approved;
  if (hasOwnClaim) return CardState.joined;
  return request;
}

/// A module shows in his list when it fits his specialty and year, or when he
/// is already in it: a record, a claim or a request keeps it visible even if
/// the teacher later edits the module's specialty.
bool showsModule({required bool fits, required CardState state}) =>
    fits || state != CardState.none;

/// How far along a student is on a module, strongest first.
const _stateRank = {
  CardState.approved: 4,
  CardState.joined: 3,
  CardState.pending: 2,
  CardState.rejected: 1,
  CardState.none: 0,
};

/// One card per module. Two catalog entries that name the same module for the
/// same specialty and year are one module to the student, whatever code each
/// was published under. The entry he is already in wins, so his record and the
/// code that reaches it stay on the card; otherwise the entry that names his
/// groups wins, then the older entry.
List<ModuleCard> dedupeCards(List<ModuleCard> cards) {
  final groups = <String, List<ModuleCard>>{};
  final order = <String>[];
  for (final c in cards) {
    final k = '${Student.normKey(c.entry.module)}|${Student.matchKey(c.entry.specialty)}|${Student.yearKey(c.entry.year)}';
    var g = groups[k];
    if (g == null) {
      g = <ModuleCard>[];
      groups[k] = g;
      order.add(k);
    }
    g.add(c);
  }
  return [for (final k in order) _mergeCards(groups[k]!)];
}

ModuleCard _mergeCards(List<ModuleCard> g) {
  if (g.length == 1) return g[0];
  final sorted = [...g]..sort((a, b) {
      final r = (_stateRank[b.state] ?? 0).compareTo(_stateRank[a.state] ?? 0);
      if (r != 0) return r;
      final ga = a.entry.groups.isEmpty ? 0 : 1;
      final gb = b.entry.groups.isEmpty ? 0 : 1;
      if (ga != gb) return gb.compareTo(ga);
      return a.entry.id.compareTo(b.entry.id);
    });
  final w = sorted.first;
  String firstText(List<String> v) => v.firstWhere((t) => t.isNotEmpty, orElse: () => '');
  return ModuleCard(
    w.entry,
    w.state,
    matched: g.any((c) => c.matched),
    research: firstText([for (final c in g) c.research]),
    prof: firstText([for (final c in g) c.prof]),
    reason: firstText([for (final c in g) c.reason]),
  );
}

/// One module card on a student's home: published by a teacher for his
/// specialty, year and group, with where the student stands.
class ModuleCard {
  final CatalogEntry entry;
  final CardState state;
  /// True when the module's specialty and group match what the student typed.
  final bool matched;
  /// Title of the research the teacher assigned to him in this module, if any.
  final String research;
  /// Teacher name and title from the student's own record (approved cards only).
  final String prof;
  /// Why the platform turned the request down (rejected cards only).
  final String reason;
  const ModuleCard(this.entry, this.state, {this.matched = false, this.research = '', this.prof = '', this.reason = ''});
}

/// Reads the PII-free projection written by the teacher. Only `get` is allowed
/// by the security rules, so a student can fetch exactly one record, and only
/// after the teacher approved his request for that module.
/// The claim went through but the teacher's list refused the empty row. The
/// student is in the module and the teacher cannot see him, so the screen says
/// so instead of reporting a clean join.
class JoinRowRefused implements Exception {
  final String code;
  const JoinRowRefused(this.code);
}

abstract class PortalSource {
  Future<PortalData?> fetch(String code, String regNo);

  /// Module cards that match the student's specialty, year and group.
  Future<List<ModuleCard>> cards(Account a) async => const [];

  /// Joins the module at once, binding the student to his record.
  Future<void> requestJoin(String code, String bac, String name,
      {String group = '', String first = '', String last = '', String specialty = '', String year = ''}) async {}

  /// The student's own submitted-file record for this module, if any.
  Future<Submission?> submission(String code, String reg) async => null;
  Future<void> saveSubmission(String code, String reg, Submission s) async {}
}

class FirestorePortalSource extends PortalSource {
  @override
  Future<List<ModuleCard>> cards(Account a) async {
    final db = FirebaseFirestore.instance;
    final q = await db.collection('catalog').limit(300).get();
    final entries = [
      for (final d in q.docs) CatalogEntry.fromMap(d.id, d.data())
    ].where((e) => e.code.isNotEmpty).toList()
      ..sort((x, y) => x.module.compareTo(y.module));
    // An entry can exist under both the old (teacher) and new (code) key
    // while a teacher migrates; show each module once.
    final seen = <String>{};
    entries.retainWhere((e) => seen.add(e.code));
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    final regKey = Student.regKeyOf(a.bac);
    final out = <ModuleCard>[];
    for (final e in entries) {
      final portal = db.collection('portals').doc(e.code);
      var request = CardState.none;
      var research = '';
      var prof = '';
      var reason = '';
      var hasRecord = false;
      var hasClaim = false;
      try {
        final r = await portal.collection('records').doc(regKey).get();
        hasRecord = r.exists;
        final info = r.data()?['researchInfo'];
        if (info is Map && info['notified'] == true) {
          research = (info['title'] ?? '').toString().trim();
        }
        final pf = r.data()?['prof'];
        if (pf is Map) {
          prof = [(pf['title'] ?? '').toString().trim(), (pf['name'] ?? '').toString().trim()].where((e) => e.isNotEmpty).join(' ');
        }
        if (!hasRecord) {
          final (s2, why) = await _requestInfo(portal, uid);
          request = s2;
          reason = why;
        }
      } on FirebaseException catch (ex) {
        if (ex.code != 'permission-denied') rethrow;
        final (s2, why) = await _requestInfo(portal, uid);
        request = s2;
        reason = why;
      }
      // His own claim: the document the join writes. Without reading it a
      // student who joined with the module code saw nothing at all.
      if (!hasRecord) {
        try {
          final c = await portal.collection('claims').doc(regKey).get();
          hasClaim = c.exists && (c.data()?['uid'] ?? '').toString() == uid && uid.isNotEmpty;
        } on FirebaseException catch (ex) {
          if (ex.code != 'permission-denied') rethrow;
        }
      }
      final st = cardStateOf(hasRecord: hasRecord, hasOwnClaim: hasClaim, request: request);
      final fits = _fits(e, a);
      // His modules: the ones of his specialty and year, plus every module he
      // is already in, so no approval or join is ever lost.
      if (!showsModule(fits: fits, state: st)) continue;
      out.add(ModuleCard(e, st, matched: fits, research: research, prof: prof, reason: reason));
    }
    return dedupeCards(out);
  }

  /// Same specialty, and the same year when both sides have one.
  bool _fits(CatalogEntry e, Account a) {
    final sp = Student.matchKey(a.specialty);
    if (sp.isEmpty || Student.matchKey(e.specialty) != sp) return false;
    return Student.yearFits(a.year, e.year);
  }

  /// Where the student stands on this module: no request, one waiting for the
  /// platform, or one the platform turned down (with its reason).
  Future<(CardState, String)> _requestInfo(DocumentReference<Map<String, dynamic>> portal, String uid) async {
    try {
      final d = await portal.collection('requests').doc(uid).get();
      if (!d.exists) return (CardState.none, '');
      final data = d.data() ?? const <String, dynamic>{};
      final status = (data['status'] ?? 'pending').toString();
      if (status == 'rejected') return (CardState.rejected, (data['reason'] ?? '').toString());
      return (CardState.pending, '');
    } on FirebaseException {
      return (CardState.none, '');
    }
  }

  @override
  Future<void> requestJoin(String code, String bac, String name,
      {String group = '', String first = '', String last = '', String specialty = '', String year = ''}) async {
    final user = FirebaseAuth.instance.currentUser!;
    // Joining is immediate now: the module code is shared in class, and the
    // rules accept the claim for any live verified student who holds it. The
    // same batch puts him on the teacher's list with an empty row, so he shows
    // up where the teacher expects him, with no marks and no attendance. The
    // teacher can still delete the claim or the row and put him out.
    final portal = FirebaseFirestore.instance.collection('portals').doc(code.trim());
    final reg = bac.trim();
    final row = {
      'firstName': first,
      'lastName': last,
      'group': group,
      'gk': Student.groupKey(group),
      'attendanceRate': 0,
      'sessions': <String, String>{},
      'research': 0,
      'researchInfo': <Map<String, dynamic>>[],
      'exam1': 0,
      'exam2': 0,
      'participation': 0,
      'attendancePoints': 0,
      'average': 0,
    };
    // The claim lands first, on its own. The rule that lets a student add
    // himself to the teacher's list checks that his claim is already stored,
    // and a batch never sees its own writes, so claim and row in one batch is
    // refused as a whole and only the claim survives.
    // It is created only when it is missing: the rules forbid updating a claim,
    // so a second attempt at the same registration must not write it again.
    final claim = portal.collection('claims').doc(reg);
    var haveClaim = false;
    try {
      final c = await claim.get();
      haveClaim = c.exists;
      final owner = (c.data()?['uid'] ?? '').toString();
      if (haveClaim && owner.isNotEmpty && owner != user.uid) {
        throw const JoinRowRefused('claim-taken');
      }
    } on FirebaseException {
      haveClaim = false; // unreadable means nothing we can rely on
    }
    if (!haveClaim) {
      try {
        await claim.set({'uid': user.uid, 'name': name});
      } on FirebaseException catch (e) {
        if (e.code != 'already-exists') throw JoinRowRefused(e.code);
      }
    }
    // That rule also pins the group key to the one on his account, so take it
    // from there instead of recomputing it from the group typed today.
    var gk = (row['gk'] ?? '').toString();
    try {
      final acc = await FirebaseFirestore.instance.collection('accounts').doc(user.uid).get();
      if (acc.exists) {
        gk = (acc.data()?['gk'] ?? '').toString();
        // Land him in his own group's card even when the screen had no group
        // to pass: his account is the one place that holds it.
        if ((row['group'] ?? '').toString().isEmpty) {
          row['group'] = (acc.data()?['group'] ?? '').toString();
        }
      }
    } on FirebaseException {
      // Keep the computed key; the row write below says so if it is wrong.
    }
    row['gk'] = gk;
    final rec = portal.collection('records').doc(Student.regKeyOf(reg));
    final there = await rec.get();
    if (there.exists) return; // the teacher already keeps a row for him
    try {
      await rec.set(row);
    } on FirebaseException catch (e) {
      // Never swallow this: the module opens, but the teacher's list does not
      // hold him, and he has to be told.
      throw JoinRowRefused(e.code);
    }
  }

  @override
  Future<Submission?> submission(String code, String reg) async {
    try {
      final d = await FirebaseFirestore.instance.collection('portals').doc(code.trim()).collection('submissions').doc(reg.trim()).get();
      return d.exists ? Submission.fromMap(d.data()!) : null;
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') return null;
      rethrow;
    }
  }

  @override
  Future<void> saveSubmission(String code, String reg, Submission s) =>
      FirebaseFirestore.instance.collection('portals').doc(code.trim()).collection('submissions').doc(reg.trim()).set(s.toMap());

  @override
  Future<PortalData?> fetch(String code, String regNo) async {
    final db = FirebaseFirestore.instance;
    final portal = db.collection('portals').doc(code.trim());
    final key = Student.regKeyOf(regNo);
    final DocumentSnapshot<Map<String, dynamic>> rec;
    try {
      rec = await portal.collection('records').doc(key).get();
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        throw const PortalDenied();
      }
      rethrow;
    }
    final head = await db.collection('portals').doc(code.trim()).get();
    if (!rec.exists) {
      // A student who joined with the module code has no row in the teacher's
      // list. His claim is the proof he is in the module, so the module still
      // opens: his own name and registration, the announcements, and nothing
      // filled in for points or attendance until the teacher adds him.
      DocumentSnapshot<Map<String, dynamic>> claim;
      try {
        claim = await portal.collection('claims').doc(key).get();
      } on FirebaseException catch (e) {
        if (e.code == 'permission-denied') throw const PortalDenied();
        rethrow;
      }
      final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
      final owner = (claim.data()?['uid'] ?? '').toString();
      if (!claim.exists || uid.isEmpty || owner != uid) return null;
      final claimed = (claim.data()?['name'] ?? '').toString().trim();
      final parts = claimed.split(RegExp(r'\s+'));
      return PortalData(
        course: (head.data()?['courseName'] ?? '').toString(),
        announcements: ((head.data()?['announcements'] as List?) ?? const [])
            .map((e) => Announcement.fromMap(Map<String, dynamic>.from(e as Map)))
            .toList(),
        record: {
          'firstName': parts.isEmpty ? claimed : parts.first,
          'lastName': parts.length > 1 ? parts.skip(1).join(' ') : '',
          'regNo': key,
          'joined': true,
        },
      );
    }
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

  /// Module code from a card. When set, no code is typed and results load at once.
  final String? code;
  const StudentPortalScreen({super.key, required this.source, this.onSignOut, this.preview, this.regNo, this.code});

  @override
  State<StudentPortalScreen> createState() => _StudentPortalScreenState();
}

class _StudentPortalScreenState extends State<StudentPortalScreen> {
  final code = TextEditingController();
  final reg = TextEditingController();
  bool loading = false;
  String? error;
  PortalData? data;
  Submission? submission;
  bool uploading = false;
  bool chatUnreadNow = false;
  String chatLast = '';

  Future<void> _loadChat() async {
    final c = widget.code, r = widget.regNo;
    if (c == null || r == null) return;
    try {
      final t = await chatSource.thread(c, r.trim());
      final seen = await chatSeenAt(c, r.trim());
      if (mounted) {
        setState(() {
          chatLast = t?.lastText ?? '';
          chatUnreadNow = chatUnread(t, seen, asTeacher: false);
        });
      }
    } catch (_) {}
  }

  /// The team's file lives under its first member's registration number, so
  /// every member of the team reads the same one.
  String? get _fileReg {
    final info = data?.record['researchInfo'];
    final owner = info is Map ? (info['uploadReg'] ?? '').toString().trim() : '';
    return owner.isNotEmpty ? owner : widget.regNo;
  }

  Future<void> _loadSubmission() async {
    final c = widget.code, r = _fileReg;
    if (c == null || r == null) return;
    try {
      final sb = await widget.source.submission(c, r);
      if (mounted) setState(() => submission = sb);
    } catch (_) {}
  }

  Future<void> _pick() async {
    final c = widget.code, r = _fileReg;
    if (c == null || r == null) return;
    final f = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: ['pdf']);
    if (f == null || f.path == null || !mounted) return;
    final bytes = await File(f.path!).readAsBytes();
    if (!mounted) return;
    if (bytes.isEmpty) {
      toast(context, 'تعذر قراءة الملف');
      return;
    }
    if (bytes.length > kMaxPdfMb * 1024 * 1024) {
      toast(context, 'الملف أكبر من $kMaxPdfMb ميغا');
      return;
    }
    if (bytes.length < 5 || String.fromCharCodes(bytes.sublist(0, 5)) != '%PDF-') {
      toast(context, 'اختر ملف PDF صالح');
      return;
    }
    setState(() => uploading = true);
    try {
      await PdfApi.instance.upload(c, bytes);
      final sb = Submission(name: f.name, bytes: bytes.length, at: DateTime.now());
      await widget.source.saveSubmission(c, r, sb);
      if (mounted) {
        setState(() => submission = sb);
        toast(context, 'تم تسليم بحثك');
      }
    } catch (_) {
      if (mounted) toast(context, 'تعذر رفع الملف. حاول مرة أخرى.');
    } finally {
      if (mounted) setState(() => uploading = false);
    }
  }

  @override
  void initState() {
    super.initState();
    data = widget.preview;
    if (widget.code != null && widget.regNo != null && widget.preview == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _go());
    }
  }

  Future<void> _go() async {
    final regValue = widget.regNo ?? reg.text;
    final codeValue = widget.code ?? code.text;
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
      if (d != null) {
        _loadSubmission();
        _loadChat();
      }
    } on PortalDenied {
      setState(() => error = 'لم توافق إدارة المنصة على طلبك بعد.');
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
        Text(widget.code == null ? 'أدخل الرمز الذي أعطاك إياه الأستاذ ورقم تسجيلك.' : 'نتائج هذا المقياس، مرتبطة برقم تسجيلك.', style: TextStyle(color: AppColors.muted)),
        const SizedBox(height: 16),
        if (widget.code == null) TextField(controller: code, decoration: const InputDecoration(labelText: 'رمز المقياس')),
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
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(error!, style: TextStyle(color: AppColors.bad)),
              const SizedBox(height: 6),
              OutlinedButton(
                onPressed: loading ? null : _go,
                child: const Text('عاود المحاولة'),
              ),
            ]),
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
    Widget gradeRow(String k, double? v) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(children: [
            Expanded(child: Text(k)),
            Text(Calc.fmt(v), style: numStyle(size: 15, weight: FontWeight.w700)),
          ]),
        );
    return ListView(padding: const EdgeInsets.all(14), children: [
      Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: kBrandGradient,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${r['firstName'] ?? ''}',
              style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text([d.course, '${r['group'] ?? ''}'].where((e) => e.isNotEmpty).join(' · '),
              style: const TextStyle(color: Colors.white70)),
        ]),
      ),
      const SizedBox(height: 14),
      if (r['joined'] == true)
        Panel(
          title: 'انضممت برمز المقياس',
          child: Text('أنت داخل المقياس. نقاطك وحضورك يظهران هنا بعد أن يضيفك الأستاذ إلى قائمته.',
              style: TextStyle(color: AppColors.muted, fontSize: 13)),
        ),
      if (r['prof'] is Map && ('${(r['prof'] as Map)['name'] ?? ''}'.isNotEmpty || '${(r['prof'] as Map)['bio'] ?? ''}'.isNotEmpty || '${(r['prof'] as Map)['title'] ?? ''}'.isNotEmpty))
        Panel(
          title: 'عن الأستاذ',
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if ('${(r['prof'] as Map)['name'] ?? ''}'.isNotEmpty)
              Text('${(r['prof'] as Map)['name']}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            if ('${(r['prof'] as Map)['title'] ?? ''}'.isNotEmpty)
              Text('${(r['prof'] as Map)['title']}', style: TextStyle(color: AppColors.muted, fontSize: 13)),
            if ('${(r['prof'] as Map)['bio'] ?? ''}'.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text('${(r['prof'] as Map)['bio']}'),
            ],
          ]),
        ),
      Row(children: [
        Expanded(child: Kpi(label: 'نسبة حضورك', value: rate == null ? '—' : '${(rate * 100).round()}%', icon: Icons.fact_check_outlined)),
        const SizedBox(width: 10),
        Expanded(child: Kpi(label: 'المعدل من 20', value: Calc.fmt(avg), icon: Icons.grade_outlined)),
      ]),
      const SizedBox(height: 8),
      if (r['researchInfo'] != null)
        StudentResearchCard(
          info: Map<String, dynamic>.from(r['researchInfo'] as Map),
          submission: submission,
          ownerName: (r['researchInfo'] is Map
              ? ((r['researchInfo'] as Map)['uploadByName'] ?? '').toString()
              : ''),
          uploading: uploading,
          onPick: widget.code == null ? null : _pick,
        ),
      if (((r['researchInfo'] as Map?)?['rubric'] as List?) != null)
        Panel(
          title: 'معايير تقييم بحثك',
          child: Column(children: [
            for (final c in ((r['researchInfo'] as Map)['rubric'] as List))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(children: [
                  Expanded(child: Text('${(c as Map)['t'] ?? ''}')),
                  Text('${Calc.fmt((c['s'] as num?)?.toDouble())} / 1', style: numStyle(size: 15, weight: FontWeight.w700)),
                ]),
              ),
          ]),
        ),
      if (widget.code != null && widget.regNo != null)
        Panel(
          title: 'التواصل والحضور',
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            OutlinedButton.icon(
              key: const ValueKey('ask-teacher'),
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46)),
              icon: Badge(isLabelVisible: chatUnreadNow, smallSize: 9, child: const Icon(Icons.forum_outlined)),
              label: Text(chatUnreadNow ? 'رد جديد من الأستاذ' : 'اسأل الأستاذ', style: const TextStyle(fontWeight: FontWeight.w700)),
              onPressed: () async {
                final first = '${r['firstName'] ?? ''}'.trim();
                await Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => ChatScreen(code: widget.code!, reg: widget.regNo!.trim(), title: 'الأستاذ', studentName: first, asTeacher: false)));
                _loadChat();
              },
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              key: const ValueKey('open-space'),
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46)),
              icon: const Icon(Icons.forum_outlined),
              label: const Text('فضاء النقاش', style: TextStyle(fontWeight: FontWeight.w700)),
              onPressed: () {
                final first = '${r['firstName'] ?? ''}'.trim();
                Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => SpaceScreen(
                        code: widget.code!,
                        title: d.course.isEmpty ? 'فضاء النقاش' : d.course,
                        asTeacher: false,
                        reg: widget.regNo!.trim(),
                        studentName: first)));
              },
            ),
            if (chatLast.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(chatLast, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.muted, fontSize: 12.5)),
              ),
            const SizedBox(height: 10),
            FilledButton.icon(
              key: const ValueKey('scan-qr'),
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(46)),
              icon: const Icon(Icons.qr_code_scanner),
              label: const Text('مسح رمز الحضور', style: TextStyle(fontWeight: FontWeight.w700)),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => ScanScreen(code: widget.code!, reg: widget.regNo!.trim(), uid: FirebaseAuth.instance.currentUser?.uid ?? ''))),
            ),
          ]),
        ),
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
            ? Text('لا توجد إعلانات', style: TextStyle(color: AppColors.muted))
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
        if (widget.code == null)
          TextButton(onPressed: () => setState(() => data = null), child: const Text('بحث آخر')),
    ]);
  }
}


/// What a student sees after sign-in: one card per module published for his
/// specialty, year and group. Results open only after the teacher approves.
class StudentHome extends StatefulWidget {
  final PortalSource source;
  final Account account;
  final Future<void> Function()? onSignOut;
  const StudentHome({super.key, required this.source, required this.account, this.onSignOut});
  @override
  State<StudentHome> createState() => _StudentHomeState();
}

class _StudentHomeState extends State<StudentHome> {
  late Future<List<ModuleCard>> cards = widget.source.cards(widget.account);
  String? busyCode;
  // "code|title" of research titles the student already opened (kept on the phone).
  Set<String> _seen = {};

  @override
  void initState() {
    super.initState();
    _loadSeen();
  }

  Future<void> _loadSeen() async {
    try {
      final p = await SharedPreferences.getInstance();
      final l = p.getStringList('seen_research') ?? const [];
      if (mounted) setState(() => _seen = l.toSet());
    } catch (_) {}
  }

  Future<void> _markSeen(ModuleCard m) async {
    if (m.research.isEmpty) return;
    setState(() => _seen = {..._seen, '${m.entry.code}|${m.research}'});
    try {
      final p = await SharedPreferences.getInstance();
      await p.setStringList('seen_research', _seen.toList());
    } catch (_) {}
  }

  final _scaffold = GlobalKey<ScaffoldState>();

  /// The way in when the module never appears in his list: the teacher's code
  /// names the module whatever his specialty or year says in the app.
  Future<void> _joinByCode() async {
    final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => JoinByCodeScreen(source: widget.source, account: widget.account),
    ));
    if (ok == true) _reload(auto: false);
  }

  void _reload({bool auto = true}) {
    setState(() {
      cards = widget.source.cards(widget.account);
    });
  }

  /// A module he is not in offers the code entry; nothing is sent from a card.
  Future<void> _request(ModuleCard c) => _joinByCode();

  @override
  Widget build(BuildContext context) {
    final a = widget.account;
    return Scaffold(
      key: _scaffold,
      backgroundColor: AppColors.bg,
      drawer: _drawer(a),
      body: FutureBuilder<List<ModuleCard>>(
        future: cards,
        builder: (c, snap) {
          final done = snap.connectionState == ConnectionState.done;
          return ListView(padding: EdgeInsets.zero, children: [
            _header(a),
            const NoticeBanner(),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 22, 16, 24),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  const Text('مقاييسي', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                  const SizedBox(width: 8),
                  if (done && !snap.hasError && snap.data!.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
                      decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(20)),
                      child: Text('${snap.data!.length}', style: numStyle(size: 13, weight: FontWeight.w700, color: AppColors.primary)),
                    ),
                ]),
                const SizedBox(height: 12),
                if (!done)
                  const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()))
                else if (snap.hasError)
                  _empty(Icons.wifi_off_rounded, 'تعذر تحميل المقاييس. تحقق من الاتصال بالإنترنت.',
                      action: 'عاود المحاولة', onAction: _reload)
                else if (snap.data!.isEmpty)
                  _empty(Icons.menu_book_outlined, 'لا توجد مقاييس لتخصصك وسنتك بعد. حين ينشر أستاذك مقياسه سيظهر هنا، وتدخل إليه برمز المقياس.',
                      action: 'عندي رمز مقياس', onAction: _joinByCode)
                else ...[
                  if (!snap.data!.any((m) => m.matched || m.state != CardState.none))
                    Padding(
                      padding: EdgeInsets.only(bottom: 12),
                      child: Text('لا يوجد مقياس يطابق تخصصك وسنتك حالياً.',
                          style: TextStyle(color: AppColors.muted, fontSize: 12.5)),
                    ),
                  for (var i = 0; i < snap.data!.length; i += 2)
                    IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Expanded(child: _card(snap.data![i])),
                      const SizedBox(width: 12),
                      if (i + 1 < snap.data!.length) Expanded(child: _card(snap.data![i + 1])) else const Spacer(),
                    ])),
                ],
              ]),
            ),
          ]);
        },
      ),
    );
  }

  Widget _drawer(Account a) {
    final initial = a.first.trim().isEmpty ? '؟' : a.first.trim().substring(0, 1);
    Widget tile(IconData icon, String label, VoidCallback onTap, {Color? color}) => ListTile(
          leading: Icon(icon, color: color ?? AppColors.primary),
          title: Text(label, style: TextStyle(color: color ?? AppColors.text, fontWeight: FontWeight.w500)),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          onTap: onTap,
        );
    return Drawer(
      backgroundColor: AppColors.surface,
      child: SafeArea(
        child: Column(children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 14),
            decoration: BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.border))),
            child: Row(children: [
              Container(
                width: 56,
                height: 56,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [Color(0xFF06639E), Color(0xFF1AB5A0)]),
                ),
                child: Text(initial, style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(a.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  Text('رقم التسجيل ${a.bac}', style: numStyle(size: 12.5, color: AppColors.muted)),
                ]),
              ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
            child: Column(children: [
              tile(Icons.library_books_outlined, 'مقاييسي', () => Navigator.pop(context)),
              tile(Icons.vpn_key_outlined, 'الانضمام برمز المقياس', () {
                Navigator.pop(context);
                _joinByCode();
              }),
              tile(Icons.refresh, 'تحديث', () {
                Navigator.pop(context);
                _reload();
              }),
              tile(Icons.settings_outlined, 'الإعدادات', () {
                Navigator.pop(context);
                Navigator.push(context, MaterialPageRoute(builder: (_) => StudentSettingsScreen(onSignOut: widget.onSignOut)));
              }),
            ]),
          ),
          const Spacer(),
          const Divider(),
          if (widget.onSignOut != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
              child: tile(Icons.logout, 'تسجيل الخروج', () {
                Navigator.pop(context);
                widget.onSignOut!();
              }, color: AppColors.bad),
            ),
        ]),
      ),
    );
  }

  Widget _header(Account a) {
    final initial = a.first.trim().isEmpty ? '؟' : a.first.trim().substring(0, 1);
    Widget chip(String t) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
          decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(20)),
          child: Text(t, style: TextStyle(color: AppColors.primary, fontSize: 12.5, fontWeight: FontWeight.w700)),
        );
    // Same identity as the teacher drawer header: white card, gradient circle
    // with the initial, primary-blue accents.
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(16, MediaQuery.of(context).padding.top + 8, 16, 16),
      decoration: BoxDecoration(color: AppColors.surface, border: Border(bottom: BorderSide(color: AppColors.border))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          IconButton(
              key: const ValueKey('student-menu'),
              tooltip: 'القائمة',
              icon: const Icon(Icons.menu),
              onPressed: () => _scaffold.currentState?.openDrawer()),
          const Text('بوابة الطالب', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          const Spacer(),
          IconButton(tooltip: 'تحديث', icon: const Icon(Icons.refresh), onPressed: _reload),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          Container(
            width: 56,
            height: 56,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [Color(0xFF06639E), Color(0xFF1AB5A0)]),
            ),
            child: Text(initial, style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(a.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text('رقم التسجيل ${a.bac}', style: numStyle(size: 13, color: AppColors.muted)),
            ]),
          ),
        ]),
        const SizedBox(height: 14),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final t in [a.specialty, a.year, a.group]) if (t.isNotEmpty) chip(t),
        ]),
      ]),
    );
  }

  Widget _empty(IconData icon, String text, {String? action, VoidCallback? onAction}) => Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
        decoration: softCard(radius: 18),
        child: Column(children: [
          Icon(icon, size: 40, color: AppColors.muted),
          const SizedBox(height: 10),
          Text(text, textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted)),
          if (action != null) ...[
            const SizedBox(height: 16),
            FilledButton(onPressed: onAction, child: Text(action)),
          ],
        ]),
      );

  Widget _card(ModuleCard m) {
    final (label, color, icon) = switch (m.state) {
      CardState.approved => ('تمت الموافقة', AppColors.good, Icons.check_circle_rounded),
      CardState.joined => ('انضممت إلى المقياس', AppColors.primary, Icons.how_to_reg_rounded),
      CardState.pending => ('في انتظار موافقة الأستاذ', AppColors.warn, Icons.hourglass_top_rounded),
      CardState.rejected => ('رُفض الطلب', AppColors.bad, Icons.cancel_outlined),
      CardState.none => ('لم تطلب بعد', AppColors.muted, Icons.lock_outline_rounded),
    };
    final open = m.state == CardState.approved || m.state == CardState.joined;
    final busy = busyCode == m.entry.code;
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: softCard(radius: 18),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(width: 5, color: color),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(11)),
                    child: Icon(Icons.menu_book_rounded, color: AppColors.primary, size: 21),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(m.entry.module, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800)),
                  ),
                ]),
                if (m.state == CardState.approved && m.prof.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Row(children: [
                    Icon(Icons.person_outline_rounded, size: 15, color: AppColors.muted),
                    const SizedBox(width: 5),
                    Expanded(child: Text(m.prof, key: ValueKey('prof-line-${m.entry.code}'), style: TextStyle(color: AppColors.muted, fontSize: 13))),
                  ]),
                ],
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(20)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(icon, size: 15, color: color),
                    const SizedBox(width: 6),
                    Flexible(child: Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 12.5))),
                  ]),
                ),
                if (m.state == CardState.approved && m.research.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Builder(builder: (_) {
                    final seen = _seen.contains('${m.entry.code}|${m.research}');
                    final c = seen ? AppColors.muted : AppColors.primary;
                    return Container(
                      key: ValueKey('research-badge-${m.entry.code}'),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                      decoration: BoxDecoration(color: c.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
                      child: Row(children: [
                        Icon(Icons.notifications_active_outlined, size: 16, color: c),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            seen ? 'بحثك: ${m.research}' : 'عنوان بحثك وصل: ${m.research}',
                            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5, color: c),
                          ),
                        ),
                      ]),
                    );
                  }),
                ],
                if (m.state == CardState.pending)
                  Padding(
                    padding: EdgeInsets.only(top: 10),
                    child: Text('طلبك القديم ما زال عند الأستاذ. تقدر تنضم برمز المقياس في أي وقت.',
                        style: TextStyle(color: AppColors.muted, fontSize: 13)),
                  ),
                if (m.state == CardState.rejected)
                  Padding(
                    padding: EdgeInsets.only(top: 10),
                    child: Text(
                      m.reason.isEmpty ? 'رُفض طلبك. يمكنك إرساله مرة أخرى.' : 'رُفض طلبك: ${m.reason}',
                      style: TextStyle(color: AppColors.bad, fontSize: 13),
                    ),
                  ),
                if (m.state != CardState.pending) ...[
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8)),
                      icon: Icon(open ? Icons.insights_rounded : Icons.vpn_key_outlined, size: 17),
                      onPressed: busy
                          ? null
                          : open
                              ? () {
                                  _markSeen(m);
                                  Navigator.of(context).push(MaterialPageRoute(
                                    builder: (_) => StudentPortalScreen(
                                      source: widget.source,
                                      regNo: widget.account.bac,
                                      code: m.entry.code,
                                    ),
                                  ));
                                }
                              : () => _request(m),
                      label: Text(m.state == CardState.approved
                          ? 'عرض نتائجي'
                          : m.state == CardState.joined
                              ? 'عرض المقياس'
                              : 'الانضمام برمز المقياس'),
                    ),
                  ),
                ],
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

/// The student's research card (design F): notification banner, title with a
/// deadline chip, the submitted file card and the upload / replace button.
class StudentResearchCard extends StatelessWidget {
  final Map<String, dynamic> info;
  final Submission? submission;
  final bool uploading;

  /// Set when a team mate owns the file: his name, so the screen says whose
  /// upload this is instead of offering a second one.
  final String ownerName;
  final VoidCallback? onPick;
  final DateTime? today;
  const StudentResearchCard(
      {super.key, required this.info, this.submission, this.uploading = false, this.onPick, this.today, this.ownerName = ''});

  Widget _chip(String t, Color c) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(color: c.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
        child: Text(t, style: TextStyle(color: c, fontSize: 12, fontWeight: FontWeight.w700)),
      );

  Widget? _deadline(String due, bool graded) {
    final d = DateTime.tryParse(due);
    if (d == null || graded) return null;
    final now = today ?? DateTime.now();
    final left = DateTime(d.year, d.month, d.day).difference(DateTime(now.year, now.month, now.day)).inDays;
    if (left < 0) return _chip('انتهى الأجل', AppColors.bad);
    if (left == 0) return _chip('آخر يوم', AppColors.warn);
    return _chip('باقي $left يوم', AppColors.warn);
  }

  Widget _page() => Container(
        width: 62,
        height: 84,
        decoration: BoxDecoration(color: AppColors.surface, border: Border.all(color: AppColors.border), borderRadius: BorderRadius.circular(6)),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (var i = 0; i < 5; i++) Container(margin: const EdgeInsets.symmetric(vertical: 3, horizontal: 8), height: 3, color: AppColors.border),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final mark = (info['mark'] as num?)?.toDouble();
    final topics = [
      for (final e in ((info['topics'] as List?) ?? const []))
        if (e is Map && (e['t'] ?? '').toString().trim().isNotEmpty)
          (title: (e['t'] ?? '').toString(), desc: (e['d'] ?? '').toString())
    ];
    final shared = (info['topicShared'] as num?)?.toInt() ?? 0;
    final multi = shared >= 2;
    final sub = submission;
    final dl = _deadline((info['due'] ?? '').toString(), mark != null);
    final canChange = mark == null && !uploading;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: softCard(radius: 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (info['notified'] == true || mark != null)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(10)),
            child: Row(children: [
              Icon(Icons.notifications_active_outlined, size: 16, color: AppColors.primary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(mark != null
                    ? 'أدخل لك الأستاذ علامة بحثك'
                    : (multi ? 'موضوع فريقك مشترك مع فريق آخر' : 'أرسل لك الأستاذ عنوان بحثك'),
                    style: TextStyle(color: AppColors.primary, fontSize: 12.5, fontWeight: FontWeight.w600)),
              ),
            ]),
          ),
        Row(children: [
          Expanded(
            child: Text('${info['title'] ?? ''}',
                style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
          ),
          ?dl,
          if (mark != null)
            Text('${mark == mark.roundToDouble() ? mark.toInt() : mark.toStringAsFixed(2)} من 6',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.primary)),
        ]),
        if (multi)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(children: [
              Icon(Icons.groups_outlined, size: 15, color: AppColors.warn),
              const SizedBox(width: 6),
              Expanded(
                child: Text('هذا الموضوع يشتغله $shared فرق في فوجك، وعلامة البحث تُحتسب لكل أعضاء الفريق.',
                    style: TextStyle(fontSize: 11.5, color: AppColors.warn, height: 1.4)),
              ),
            ]),
          ),
        if (topics.isNotEmpty) ...[
          const SizedBox(height: 10),
          for (final t in topics)
            Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Icons.article_outlined, size: 15, color: AppColors.muted),
                const SizedBox(width: 6),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(t.title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, height: 1.4)),
                    if (t.desc.isNotEmpty)
                      Text(t.desc, style: TextStyle(fontSize: 11.5, color: AppColors.muted, height: 1.4)),
                  ]),
                ),
              ]),
            ),
        ],
        const SizedBox(height: 12),
        Container(
          height: 112,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: AppColors.soft, borderRadius: BorderRadius.circular(14)),
          child: uploading
              ? Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.4)),
                  SizedBox(width: 12),
                  Text('جاري رفع الملف...', style: TextStyle(color: AppColors.muted, fontWeight: FontWeight.w600)),
                ])
              : sub == null
                  ? Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Icon(Icons.picture_as_pdf_outlined, size: 34, color: AppColors.muted),
                      const SizedBox(height: 6),
                      Text('لم يُرفع ملف بعد', style: TextStyle(color: AppColors.muted, fontWeight: FontWeight.w600)),
                      Text('PDF فقط، حتى $kMaxPdfMb ميغا. يراه أستاذك فقط.', style: TextStyle(color: AppColors.muted, fontSize: 11.5)),
                    ])
                  : Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      _page(),
                      const SizedBox(width: 14),
                      Flexible(
                        child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(sub.name, maxLines: 1, overflow: TextOverflow.ellipsis, textDirection: TextDirection.ltr,
                              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                          Text('${sub.sizeLabel} · ${sub.dateLabel}', style: TextStyle(color: AppColors.muted, fontSize: 11.5)),
                          Text('تم التسليم ✓', style: TextStyle(color: AppColors.good, fontSize: 12, fontWeight: FontWeight.w700)),
                        ]),
                      ),
                    ]),
        ),
        if (mark != null && sub != null)
          Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text('تم تقييم البحث، لا يمكن استبدال الملف.', style: TextStyle(color: AppColors.muted, fontSize: 12)),
          )
        else ...[
          const SizedBox(height: 10),
          if (ownerName.isNotEmpty)
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: AppColors.soft, borderRadius: BorderRadius.circular(12)),
              child: Row(children: [
                Icon(Icons.groups_outlined, size: 16, color: AppColors.muted),
                const SizedBox(width: 6),
                Expanded(
                  child: Text('ملف الفريق يرفعه $ownerName. علامة البحث تُحتسب لكما معاً.',
                      style: TextStyle(fontSize: 11.5, color: AppColors.muted, height: 1.4)),
                ),
              ]),
            )
          else
          FilledButton.icon(
            key: const ValueKey('upload-pdf'),
            onPressed: canChange ? onPick : null,
            icon: Icon(sub == null ? Icons.upload_file_outlined : Icons.swap_horiz, size: 20),
            label: Text(sub == null ? 'رفع البحث (PDF)' : 'استبدال الملف'),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
          ),
        ],
      ]),
    );
  }
}


/// Joining a module with the code the teacher shares in class. This is the way
/// in when the module never appears in the student's list, because the code
/// names the module whatever his specialty or year says in the app.
class JoinByCodeScreen extends StatefulWidget {
  final PortalSource source;
  final Account account;
  const JoinByCodeScreen({super.key, required this.source, required this.account});

  @override
  State<JoinByCodeScreen> createState() => _JoinByCodeState();
}

class _JoinByCodeState extends State<JoinByCodeScreen> {
  final code = TextEditingController();
  bool busy = false;

  @override
  void dispose() {
    code.dispose();
    super.dispose();
  }

  Future<void> _join() async {
    final c = code.text.trim();
    if (c.isEmpty) {
      toast(context, 'أدخل رمز المقياس الذي أعطاك إياه الأستاذ.');
      return;
    }
    setState(() => busy = true);
    final a = widget.account;
    try {
      await widget.source.requestJoin(c, a.bac, a.name,
          group: a.group, first: a.first, last: a.last, specialty: a.specialty, year: a.year);
      if (!mounted) return;
      toast(context, 'انضممت إلى المقياس');
      Navigator.pop(context, true);
    } on JoinRowRefused catch (e) {
      if (!mounted) return;
      toast(
          context,
          'انضممت إلى المقياس، لكن لم يُضف اسمك إلى قائمة الأستاذ (${e.code}). أعد المحاولة أو أخبر الأستاذ.');
      Navigator.pop(context, true);
    } on FirebaseException catch (e) {
      if (!mounted) return;
      toast(
          context,
          e.code == 'permission-denied'
              ? 'لم يُقبل الانضمام: تحقق من الرمز، ومن أن حسابك موثّق ومن أن الأستاذ نشر المقياس.'
              : 'تعذر الانضمام. تحقق من الاتصال بالإنترنت.');
    } catch (_) {
      if (mounted) toast(context, 'تعذر الانضمام. تحقق من الاتصال بالإنترنت.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.account;
    return Scaffold(
      appBar: AppBar(title: const Text('الانضمام برمز المقياس')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('الرمز الذي أعطاك إياه الأستاذ في القسم.',
              style: TextStyle(color: AppColors.muted, fontSize: 13.5)),
          const SizedBox(height: 14),
          TextField(
            controller: code,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(labelText: 'رمز المقياس'),
          ),
          const SizedBox(height: 10),
          Text('رقم تسجيلك: ${a.bac}',
              style: numStyle(size: 13, color: AppColors.muted)),
          const SizedBox(height: 18),
          FilledButton(
            onPressed: busy ? null : _join,
            child: busy
                ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Text('انضم إلى المقياس'),
          ),
          const SizedBox(height: 14),
          Text('لازم رقم تسجيلك وفوجك يكونو في قائمة الأستاذ، وإلا ما يقبلش الانضمام.',
              style: TextStyle(color: AppColors.muted, fontSize: 12.5)),
        ],
      ),
    );
  }
}
