import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/backend.dart';

import '../auth_service.dart';
import '../calc.dart';
import '../chat.dart';
import '../models.dart';
import '../structure.dart';
import '../pdf_service.dart';
import '../theme.dart';
import 'notes_sheet.dart';
import 'notice_banner.dart';
import 'chat_screens.dart';
import 'discussion_screens.dart';
import 'about.dart' show AboutScreen;
import 'more.dart' show StudentSettingsScreen;
import 'qr_screens.dart';
import '../widgets.dart';
import '../design_system.dart';
import 'research_mgmt.dart' show softCard, kBrandGradient;

enum CardState { none, pending, approved, rejected, joined }

/// Where a student stands on one module: the teacher's roster row is the only
/// word, because membership comes from his profile and never from a join.
CardState cardStateOf({required bool hasRecord, CardState request = CardState.none}) =>
    hasRecord ? CardState.approved : request;

/// What a student's card says about a module he holds: a claim he wrote when
/// he joined, or a record already in the teacher's list, both mean he is in.
/// A request document never decides it, so no card can sit waiting for an
/// approval that no longer exists.
CardState cardStateOfMembership({required bool hasRecord, required bool claim}) =>
    (hasRecord || claim) ? CardState.joined : CardState.none;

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
abstract class PortalSource {
  Future<PortalData?> fetch(String code, String regNo);

  /// Module cards that match the student's specialty, year and group.
  Future<List<ModuleCard>> cards(Account a) async => const [];

  /// Sends his join request for this module: one document the teacher approves.
  Future requestJoin(String code, String bac, String name,
      {String group = '', String first = '', String last = '', String specialty = '', String year = ''}) async {}

  /// The student's own submitted-file record for this module, if any.
  Future<Submission?> submission(String code, String reg) async => null;
  Future<void> saveSubmission(String code, String reg, Submission s) async {}
}

/// Whether a published module belongs to this student: the teacher published
/// it for his specialty, a year that fits, and one of his groups. A student with
/// no group on his account still sees his specialty's modules, so a missing
/// group never leaves him with an empty list.
/// Whether two specialty names mean the same thing. A composite name is its
/// short form plus a branch: «علوم انسانية واجتماعية» is «علوم انسانية» for a
/// student whose registration screen offered him the long name. Equality alone
/// locked every such student out of his teacher's module.
bool specialtyTextFits(String mine, String theirs) {
  final a = Student.matchKey(mine);
  final b = Student.matchKey(theirs);
  if (a.isEmpty || b.isEmpty) return false;
  return a == b || b.startsWith('$aو') || a.startsWith('$bو');
}

bool moduleFits(CatalogEntry e, Account a) {
  if (!specialtyTextFits(a.specialty, e.specialty)) return false;
  if (!Student.yearFits(a.year, e.year)) return false;
  final gk = Student.groupKey(a.group);
  if (gk.isEmpty || e.groups.isEmpty) return true;
  return e.groups.any((g) => Student.groupKey(g) == gk);
}

class FirestorePortalSource extends PortalSource {
  @override
  Future<List<ModuleCard>> cards(Account a) async {
    final db = FirebaseFirestore.instance;
    // One read of the tree, cached for the session. If it fails, the text
    // fields decide and the list still comes back.
    final structure = await StructureSource.load();
    final q = await db.collection('catalog').limit(300).get();
    final entries = [
      for (final d in q.docs) CatalogEntry.fromMap(d.id, d.data())
    ].where((e) => e.code.isNotEmpty).toList()
      ..sort((x, y) => x.module.compareTo(y.module));
    // An entry can exist under both the old (teacher) and new (code) key
    // while a teacher migrates; show each module once.
    final seen = <String>{};
    entries.retainWhere((e) => seen.add(e.code));
    final regKey = Student.regKeyOf(a.bac);
    final uid = currentUid ?? '';
    final out = <ModuleCard>[];
    for (final e in entries) {
      final portal = db.collection('portals').doc(e.code);
      var research = '';
      var prof = '';
      var reason = '';
      var hasRecord = false;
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
      } on FirebaseException catch (ex) {
        if (ex.code != 'permission-denied') rethrow;
      }
      // Membership is what he holds, not what he asked for: the claim he
      // writes when he joins, or a record the teacher's own list already
      // carries. The request document is only the teacher's note that he
      // arrived; it never decides what the student sees.
      var claim = false;
      try {
        final c = await portal.collection('claims').doc(regKey).get();
        claim = c.exists && (uid.isEmpty || (c.data()?['uid'] ?? '') == uid);
      } on FirebaseException catch (ex) {
        if (ex.code != 'permission-denied') rethrow;
      }
      final st = cardStateOfMembership(hasRecord: hasRecord, claim: claim);
      final fits = fitsProfile(e, a, structure);
      // His modules: the ones of his specialty and year, plus every module he
      // is already in, so no approval or join is ever lost.
      // Every published course is visible and joinable: the course itself is
      // what a student picks, and his faculty, specialty, year or group no
      // longer decide whether he may enter it.
      if (!showsModule(fits: true, state: st)) continue;
      out.add(ModuleCard(e, st, matched: fits, research: research, prof: prof, reason: reason));
    }
    return dedupeCards(out);
  }

  /// Same specialty, and the same year when both sides have one.
  bool fitsProfile(CatalogEntry e, Account a, [UniStructure? structure]) => moduleFitsProfile(e, a, structure: structure);

/// Whether a published module belongs to this student: the teacher published it
/// for his specialty, a year that fits, and one of his groups. A student with no
/// group on his account still sees his specialty's modules, so a missing group
/// never leaves him with an empty list.
bool moduleFitsProfile(CatalogEntry e, Account a, {UniStructure? structure}) {
    // The tree first: when both the module and the account carry a specialty id,
    // that id decides, so two branches with the same name never merge. Without
    // ids the text comparison below runs exactly as it always did.
    if (e.specialtyId.isNotEmpty && a.specialtyId.isNotEmpty) {
      if (e.specialtyId != a.specialtyId) return false;
    } else {
      final fitsById = e.specialtyId.isNotEmpty && structure != null && structure.matchesText(e.specialtyId, a.specialty);
      if (!fitsById && !specialtyTextFits(a.specialty, e.specialty)) return false;
    }
    if (!Student.yearFits(a.year, e.year)) return false;
    // Membership is by profile: the teacher publishes a module for a specialty
    // and a set of groups, and a student whose account carries that specialty
    // and one of those groups is in it. A student with no group on his account
    // still sees his specialty's modules, so a missing group never leaves him
    // with an empty list.
    final gk = Student.groupKey(a.group);
    if (gk.isEmpty || e.groups.isEmpty) return true;
    return e.groups.any((g) => Student.groupKey(g) == gk);
  }
  /// Where he stands on this module: nothing, or a request waiting for the teacher.

  @override
  Future requestJoin(String code, String bac, String name,
      {String group = '', String first = '', String last = '', String specialty = '', String year = ''}) async {
    final user = FirebaseAuth.instance.currentUser!;
    final portal = FirebaseFirestore.instance.collection('portals').doc(code.trim());
    // The claim is the membership: it is what his card and the teacher's list
    // read. No request document is written, so nothing on his side can sit in
    // front of him waiting for an approval that no longer exists. A request
    // left over from the old flow is cleared.
    await portal.collection('claims').doc(bac.trim()).set({
      'uid': user.uid,
      'name': name,
    });
    try {
      final stale = await portal.collection('requests').doc(user.uid).get();
      if (stale.exists) await portal.collection('requests').doc(user.uid).delete();
    } on FirebaseException {
      // nothing to clear, or the rules already forbid it: the claim stands
    }
    // His empty row in the module: this is what the teacher's list and the
    // student page both read, so joining alone is enough — nobody has to add
    // him. A row that is already there (the teacher's own list, with marks on
    // it) is left exactly as it is.
    try {
      final regKey = Student.regKeyOf(bac.trim());
      final row = await portal.collection('records').doc(regKey).get();
      if (!row.exists) {
        final parts = name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
        await portal.collection('records').doc(regKey).set({
          'firstName': first.trim().isNotEmpty ? first.trim() : (parts.isNotEmpty ? parts.first : ''),
          'lastName': last.trim().isNotEmpty ? last.trim() : (parts.length > 1 ? parts.skip(1).join(' ') : ''),
          'group': group.trim(),
          'gk': Student.groupKey(group),
          'attendanceRate': 0,
          'sessions': <String, dynamic>{},
          'research': 0,
          'exam1': 0,
          'exam2': 0,
          'participation': 0,
          'attendancePoints': 0,
          'average': 0,
        });
      }
    } on FirebaseException {
      // the claim still stands; the row is written again next time he opens it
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
      final uid = currentUid ?? '';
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
        if (d == null) {
          error = widget.code != null
              ? 'مازال ما تسجلتيش عند الأستاذ.'
              : 'لم نجد هذا الرقم. تحقق من الرمز ورقم التسجيل.';
        }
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
    // Each criterion shows its own scale, so «1.00» reads as 1 out of 6 and
    // not as a bare number.
    Widget gradeRow(String k, double? v, double max, {bool last = false}) => Container(
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: last
              ? null
              : BoxDecoration(
                  border: Border(bottom: BorderSide(color: Ds.line, width: 1)),
                ),
          child: Row(children: [
            Expanded(
                child: Text(k,
                    style: TextStyle(fontFamily: Ds.fontFamily, fontSize: 13.5, color: Ds.body))),
            // One text, so the reading order is unambiguous in Arabic:
            // «1.00 من 6.00».
            Text('${Calc.fmt(v)} من ${Calc.fmt(max)}',
                style: numStyle(size: 14.5, weight: FontWeight.w700)),
          ]),
        );
    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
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
        DsCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const DsHead(icon: Icons.check_circle_outline, title: 'انضممت برمز المقياس'),
            const SizedBox(height: 12),
            DsInfoRow('أنت داخل المقياس. حين يضيفك الأستاذ إلى قائمته تظهر هنا نقاطك وحضورك وحصصك.',
                icon: Icons.schedule),
          ]),
        ),
      if (r['prof'] is Map && ('${(r['prof'] as Map)['name'] ?? ''}'.isNotEmpty || '${(r['prof'] as Map)['bio'] ?? ''}'.isNotEmpty || '${(r['prof'] as Map)['title'] ?? ''}'.isNotEmpty))
        DsCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            DsHead(
              icon: Icons.person_outline,
              title: 'عن الأستاذ',
              subtitle: '${(r['prof'] as Map)['title'] ?? ''}'.isEmpty ? null : '${(r['prof'] as Map)['title']}',
            ),
            if ('${(r['prof'] as Map)['name'] ?? ''}'.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text('${(r['prof'] as Map)['name']}',
                  style: TextStyle(
                      fontFamily: Ds.fontFamily, fontSize: 15, fontWeight: FontWeight.w800, color: Ds.ink)),
            ],
            if ('${(r['prof'] as Map)['bio'] ?? ''}'.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(color: Ds.soft, borderRadius: const BorderRadius.all(Ds.rField)),
                child: Text('${(r['prof'] as Map)['bio']}',
                    style: TextStyle(fontFamily: Ds.fontFamily, fontSize: 13, color: Ds.body, height: 1.55)),
              ),
            ],
          ]),
        ),
      Row(children: [
        Expanded(child: Kpi(label: 'نسبة حضورك', value: rate == null ? '—' : '${(rate * 100).round()}%', icon: Icons.fact_check_outlined)),
        const SizedBox(width: 10),
        Expanded(child: Kpi(label: 'نقاط المراقبة المستمرة /20', value: Calc.fmt(avg), icon: Icons.grade_outlined)),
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
        DsCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            DsHead(
              icon: Icons.rule_outlined,
              title: 'معايير تقييم بحثك',
              pill: '${((r['researchInfo'] as Map)['rubric'] as List).length}',
            ),
            const SizedBox(height: 10),
            for (var i = 0; i < ((r['researchInfo'] as Map)['rubric'] as List).length; i++)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 11),
                decoration: i == 0
                    ? null
                    : BoxDecoration(border: Border(top: BorderSide(color: Ds.line, width: 1))),
                child: Row(children: [
                  Expanded(
                      child: Text('${(((r['researchInfo'] as Map)['rubric'] as List)[i] as Map)['t'] ?? ''}',
                          style: TextStyle(fontFamily: Ds.fontFamily, fontSize: 13.5, color: Ds.body))),
                  Text(
                      '${Calc.fmt(((((r['researchInfo'] as Map)['rubric'] as List)[i] as Map)['s'] as num?)?.toDouble())} / 1',
                      style: TextStyle(
                          fontFamily: Ds.fontFamily, fontSize: 14.5, fontWeight: FontWeight.w800, color: Ds.ink)),
                ]),
              ),
          ]),
        ),
      if (widget.code != null && widget.regNo != null)
        DsCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const DsHead(icon: Icons.forum_outlined, title: 'التواصل والحضور'),
            const SizedBox(height: 14),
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
                  builder: (_) => ScanScreen(code: widget.code!, reg: widget.regNo!.trim(), uid: currentUid ?? ''))),
            ),
          ]),
        ),
      DsCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const DsHead(icon: Icons.grade_outlined, title: 'النقاط', subtitle: 'نقاط المراقبة المستمرة من 20'),
          const SizedBox(height: 12),
          gradeRow('البحوث', n('research'), 6),
          gradeRow('الامتحان 1', n('exam1'), 5),
          gradeRow('الامتحان 2', n('exam2'), 5),
          gradeRow('المشاركة', n('participation'), 2),
          gradeRow('الحضور', n('attendancePoints'), 2, last: true),
        ]),
      ),
      DsCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          DsHead(
            icon: Icons.event_available_outlined,
            title: 'حصصك',
            pill: keys.isEmpty ? null : '${keys.length}',
          ),
          const SizedBox(height: 14),
          keys.isEmpty
              ? Text('لا حصص بعد', style: TextStyle(fontFamily: Ds.fontFamily, fontSize: 13, color: Ds.muted))
              : Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final k in keys)
                    Builder(builder: (_) {
                      final st = AttStatusX.parse(sessions[k] as String?);
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                        decoration: BoxDecoration(
                          color: statusColor(st.label).withValues(alpha: 0.10),
                          borderRadius: const BorderRadius.all(Ds.rPill),
                        ),
                        child: Text('ح$k ${st.label}',
                            style: TextStyle(
                                fontFamily: Ds.fontFamily,
                                fontWeight: FontWeight.w700,
                                color: statusColor(st.label),
                                fontSize: 12.5)),
                      );
                    }),
                ]),
        ]),
      ),
      DsCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          DsHead(
            icon: Icons.campaign_outlined,
            title: 'الإعلانات',
            pill: d.announcements.isEmpty ? null : '${d.announcements.length}',
          ),
          const SizedBox(height: 10),
          if (d.announcements.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(children: [
                Icon(Icons.notifications_none, size: 18, color: Ds.muted),
                const SizedBox(width: 8),
                Text('لا توجد إعلانات',
                    style: TextStyle(fontFamily: Ds.fontFamily, fontSize: 13, color: Ds.muted)),
              ]),
            )
          else
            for (var i = 0; i < d.announcements.take(5).length; i++)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 11),
                decoration: i == 0
                    ? null
                    : BoxDecoration(border: Border(top: BorderSide(color: Ds.line, width: 1))),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(d.announcements[i].text,
                      style: TextStyle(
                          fontFamily: Ds.fontFamily, fontSize: 13.5, color: Ds.ink, height: 1.5)),
                  const SizedBox(height: 5),
                  Text(d.announcements[i].date,
                      style: TextStyle(fontFamily: Ds.fontFamily, fontSize: 11.5, color: Ds.muted)),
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

  void _reload({bool auto = true}) {
    setState(() {
      cards = widget.source.cards(widget.account);
    });
  }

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
                  _empty(Icons.menu_book_outlined, 'لا توجد مقاييس لتخصصك وفوجك بعد. حين ينشر أستاذك مقياسه سيظهر هنا.')
                else ...[
                  if (!snap.data!.any((m) => m.matched || m.state != CardState.none))
                    Padding(
                      padding: EdgeInsets.only(bottom: 12),
                      child: Text('لا يوجد مقياس يطابق تخصصك وسنتك حالياً.',
                          style: TextStyle(color: AppColors.muted, fontSize: 12.5)),
                    ),
                  // One module per row, full width: on a phone the two-column
                  // grid squeezed the module name and the professor's name
                  // into two cramped lines each.
                  for (final m in snap.data!) _card(m),
                ],
              ]),
            ),
          ]);
        },
      ),
    );
  }

  Widget _drawer(Account a) {
    void go(VoidCallback f) {
      Navigator.pop(context);
      f();
    }

    return Drawer(
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.horizontal(left: Radius.circular(24))),
      child: SafeArea(
        child: Column(children: [
          _drawerHead(a),
          Expanded(
            child: SingleChildScrollView(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const DrawerSection('الأقسام'),
                DrawerTile(
                  icon: Icons.sticky_note_2_outlined,
                  label: 'ملاحظات الأستاذ',
                  hint: 'ما كتبه أستاذك على علامتك أو غيابك',
                  onTap: () => go(() => Navigator.push(context,
                      MaterialPageRoute(builder: (_) => const MyNotesScreen()))),
                ),
                DrawerTile(icon: Icons.library_books_outlined, label: 'مقاييسي', selected: true, onTap: () => go(() {})),
                DrawerTile(icon: Icons.refresh, label: 'تحديث', onTap: () => go(_reload)),
                const DrawerSection('الحساب'),
                DrawerTile(
                  icon: Icons.settings_outlined,
                  label: 'الإعدادات',
                  onTap: () => go(() => Navigator.push(context,
                      MaterialPageRoute(builder: (_) => StudentSettingsScreen(onSignOut: widget.onSignOut)))),
                ),
                // The same About screen the teacher has, with the student's own
                // steps and the student role on a problem report.
                DrawerTile(
                  icon: Icons.info_outline,
                  label: 'حول التطبيق',
                  onTap: () => go(() => Navigator.push(context,
                      MaterialPageRoute(builder: (_) => const AboutScreen(role: 'student')))),
                ),
                const SizedBox(height: 8),
              ]),
            ),
          ),
          if (widget.onSignOut != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 4, 10, 10),
              child: DrawerTile(
                icon: Icons.logout,
                label: 'تسجيل الخروج',
                tone: AppColors.bad,
                onTap: () => go(() => widget.onSignOut!()),
              ),
            ),
        ]),
      ),
    );
  }

  /// The student's identity block: same tinted panel and gradient initial as
  /// the teacher's drawer, with his registration number under his name.
  Widget _drawerHead(Account a) {
    final initial = a.first.trim().isEmpty ? '؟' : a.first.trim().substring(0, 1);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 22, 16, 16),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.06),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(22)),
      ),
      child: Row(children: [
        Container(
          width: 56,
          height: 56,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: [Color(0xFF06639E), Color(0xFF1AB5A0)]),
          ),
          child: Text(initial, style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(a.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            const SizedBox(height: 3),
            Text('رقم التسجيل ${a.bac}', style: numStyle(size: 12.5, color: AppColors.muted)),
          ]),
        ),
      ]),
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
        decoration: softCard(),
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
  void _openModule(ModuleCard m) {
    _markSeen(m);
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => StudentPortalScreen(
        source: widget.source,
        regNo: widget.account.bac,
        code: m.entry.code,
      ),
    ));
  }

  Future<void> _sendRequest(ModuleCard m) async {
    final a = widget.account;
    setState(() => busyCode = m.entry.code);
    try {
      await widget.source.requestJoin(m.entry.code, a.bac, a.name,
          group: a.group, first: a.first, last: a.last, specialty: a.specialty, year: a.year);
      if (mounted) toast(context, 'أنت الآن في المقياس. الأستاذ يراك في قائمته.');
    } on FirebaseException catch (e) {
      // A refused write is a fact about his profile, not about his connection.
      if (mounted) {
        toast(
          context,
          e.code == 'permission-denied'
              ? 'لم يُقبل الطلب: تخصصك أو سنتك لا يطابقان هذا المقياس. راجع بيانات حسابك أو اطلب من الأستاذ.'
              : 'تعذر إرسال الطلب. تحقق من الاتصال ثم أعد المحاولة.',
        );
      }
    } catch (_) {
      if (mounted) toast(context, 'تعذر إرسال الطلب. تحقق من الاتصال ثم أعد المحاولة.');
    } finally {
      if (mounted) setState(() => busyCode = '');
      _reload();
    }
  }


  /// «كلية … ← قسم … ← سنة … ← شعبة …» for the module's own place in the tree.
  /// Empty when the module is not linked, and then nothing extra is shown.
  String _pathOf(ModuleCard m) {
    final s = StructureSource.cached;
    if (s == null || m.entry.specialtyId.isEmpty) return '';
    return s.pathOf(m.entry.specialtyId);
  }

  /// Whether he is in the module: a claim of his own or a record of the
  /// teacher's list. Both mean the same thing to him now.
  bool _inCourse(ModuleCard m) =>
      m.state == CardState.joined || m.state == CardState.approved;

  Widget _card(ModuleCard m) {
    final (label, color, icon) = switch (m.state) {
      CardState.approved || CardState.joined => ('أنت في المقياس', AppColors.good, Icons.check_circle_rounded),
      CardState.pending || CardState.rejected || CardState.none =>
        ('مازال ما تسجلتيش عند الأستاذ', AppColors.muted, Icons.lock_outline_rounded),
    };
    final busy = busyCode == m.entry.code;
    Widget pill() => Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          decoration: BoxDecoration(color: color.withValues(alpha: 0.11), borderRadius: const BorderRadius.all(Ds.rPill)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 5),
            Flexible(
              child: Text(label,
                  style: TextStyle(
                      fontFamily: Ds.fontFamily, color: color, fontWeight: FontWeight.w800, fontSize: 11.5)),
            ),
          ]),
        );
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Ds.card,
        borderRadius: const BorderRadius.all(Ds.rCard),
        boxShadow: Ds.cardShadow,
      ),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          DsIconTile(Icons.menu_book_rounded, tint: color == AppColors.muted ? Ds.muted : color, size: 42),
          const SizedBox(width: 12),
          Expanded(
            child: Text(m.entry.module,
                style: TextStyle(
                    fontFamily: Ds.fontFamily, fontSize: 14.5, fontWeight: FontWeight.w800, color: Ds.ink)),
          ),
        ]),
        if (_pathOf(m).isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(_pathOf(m),
              key: ValueKey('path-${m.entry.code}'),
              style: TextStyle(fontFamily: Ds.fontFamily, fontSize: 11.5, height: 1.5, color: Ds.muted)),
        ],
        const SizedBox(height: 12),
        Row(children: [Flexible(child: pill())]),
        if (m.state == CardState.approved && m.prof.isNotEmpty) ...[
          const SizedBox(height: 10),
          Row(children: [
            Icon(Icons.person_outline_rounded, size: 15, color: Ds.muted),
            const SizedBox(width: 5),
            Expanded(
                child: Text(m.prof,
                    key: ValueKey('prof-line-${m.entry.code}'),
                    style: TextStyle(fontFamily: Ds.fontFamily, color: Ds.muted, fontSize: 13))),
          ]),
        ],
        if (m.state == CardState.approved && m.research.isNotEmpty) ...[
          const SizedBox(height: 10),
          Builder(builder: (_) {
            final seen = _seen.contains('${m.entry.code}|${m.research}');
            final c = seen ? AppColors.muted : AppColors.primary;
            return Container(
              key: ValueKey('research-badge-${m.entry.code}'),
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
              decoration: BoxDecoration(color: c.withValues(alpha: 0.09), borderRadius: const BorderRadius.all(Ds.rField)),
              child: Row(children: [
                Icon(Icons.notifications_active_outlined, size: 16, color: c),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    seen ? 'بحثك: ${m.research}' : 'عنوان بحثك وصل: ${m.research}',
                    style: TextStyle(fontFamily: Ds.fontFamily, fontWeight: FontWeight.w700, fontSize: 12.5, color: c),
                  ),
                ),
              ]),
            );
          }),
        ],
        ...[
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8)),
              icon: Icon(_inCourse(m) ? Icons.insights_rounded : Icons.person_add_alt_1_rounded, size: 18),
              onPressed: busy ? null : () => _inCourse(m) ? _openModule(m) : _sendRequest(m),
              label: Text(_inCourse(m) ? 'عرض المقياس' : 'طلب الانضمام'),
            ),
          ),
        ],
      ]),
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
        decoration: BoxDecoration(color: c.withValues(alpha: 0.12), borderRadius: const BorderRadius.all(Ds.rPill)),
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
      decoration: softCard(),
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
          decoration: BoxDecoration(color: Ds.soft, borderRadius: const BorderRadius.all(Ds.rButton)),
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
              decoration: BoxDecoration(color: Ds.soft, borderRadius: const BorderRadius.all(Ds.rField)),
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
              shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Ds.rButton)),
            ),
          ),
        ],
      ]),
    );
  }
}
