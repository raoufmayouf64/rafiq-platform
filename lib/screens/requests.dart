import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../models.dart';
import '../structure.dart';
import '../theme.dart';
import '../widgets.dart';
import 'research_mgmt.dart' show softCard;

/// Students who asked to see this module's results. Nothing is visible to a
/// student until the teacher approves him here.
class RequestsScreen extends StatefulWidget {
  const RequestsScreen({super.key});
  @override
  State<RequestsScreen> createState() => _RequestsScreenState();
}

class _RequestsScreenState extends State<RequestsScreen> {
  Future<List<JoinRequest>>? future;
  List<Joiner> joiners = const [];
  bool busy = false;

  String get _code => context.read<AppState>().course.portalCode;

  void _load() {
    final code = _code;
    final f = code.isEmpty ? Future.value(const <JoinRequest>[]) : context.read<AppState>().store.listRequests(code);
    setState(() {
      future = f;
    });
    _loadJoiners();
  }

  /// The students who joined with the code and are not in his list. They see
  /// the module, so he has to be able to see them and put them out.
  Future<void> _loadJoiners() async {
    final code = _code;
    if (code.isEmpty) return;
    try {
      final list = await context.read<AppState>().store.listJoiners(code);
      if (mounted) setState(() => joiners = list);
    } catch (_) {
      if (mounted) setState(() => joiners = const []);
    }
  }

  Future<void> _removeJoiner(AppState app, Joiner j) async {
    if (!await confirmDialog(context, 'إخراج ${j.name.isEmpty ? j.reg : j.name} من المقياس؟ يستطيع أن ينضم من جديد بنفس الرمز.', ok: 'إخراج', danger: true)) return;
    setState(() => busy = true);
    try {
      await app.store.resetClaim(_code, j.reg);
      if (mounted) toast(context, 'تم إخراجه');
    } catch (_) {
      if (mounted) toast(context, 'تعذر الإخراج. تحقق من الاتصال ثم أعد المحاولة.');
    } finally {
      if (mounted) setState(() => busy = false);
      _loadJoiners();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    future ??= _initial();
  }

  Future<List<JoinRequest>> _initial() {
    final code = context.read<AppState>().course.portalCode;
    return code.isEmpty ? Future.value(const []) : context.read<AppState>().store.listRequests(code);
  }

  Student? _record(AppState app, JoinRequest r) {
    final key = Student.regKeyOf(r.bac);
    for (final s in app.students) {
      if (s.regKey == key) return s;
    }
    // The file and the account rarely agree on punctuation: 2024/001 in his
    // Excel and 2024001 typed by the student are one person. Match on the
    // digits alone, and only when exactly one row carries them.
    final digits = _regDigits(r.bac);
    if (digits.isEmpty) return null;
    Student? hit;
    for (final s in app.students) {
      if (_regDigits(s.regNo) != digits) continue;
      if (hit != null) return null;
      hit = s;
    }
    return hit;
  }

  static String _regDigits(String v) =>
      Student.normKey(v).replaceAll(RegExp(r'[^0-9]'), '');

  /// Rows that could be the same person when the number matches none of
  /// his: the same full name in either order, the same group first. He
  /// decides; the app never picks one by itself.
  List<Student> _candidates(AppState app, JoinRequest r) {
    if (_record(app, r) != null) return const [];
    final full = '${r.first} ${r.last}'.trim();
    final want = _nameTokens(full.isEmpty ? r.name : full);
    if (want.isEmpty) return const [];
    final out = <Student>[];
    for (final s in app.students) {
      final have = _nameTokens('${s.firstName} ${s.lastName}');
      if (have.isEmpty) continue;
      if (have.join(' ') == want.join(' ')) out.add(s);
    }
    out.sort((a, b) {
      final ga = Student.groupKey(a.group) == Student.groupKey(r.group) ? 0 : 1;
      final gb = Student.groupKey(b.group) == Student.groupKey(r.group) ? 0 : 1;
      if (ga != gb) return ga - gb;
      return a.regNo.compareTo(b.regNo);
    });
    return out.take(3).toList();
  }

  static List<String> _nameTokens(String v) {
    final parts = Student.normKey(v).split(RegExp(r'\s+')).where((x) => x.isNotEmpty).toList()
      ..sort();
    return parts;
  }

  /// A request can be approved when the student is already in the teacher's
  /// list, or when he told us his group so he can be added to the list.
  bool _canApprove(AppState app, JoinRequest r) => _record(app, r) != null || r.group.trim().isNotEmpty;

  Future<void> _approve(AppState app, JoinRequest r, {Student? attachTo, String? group}) async {
    setState(() => busy = true);
    try {
      final c = app.course;
      final list = [...app.students];
      var st = attachTo ?? _record(app, r);
      final wantGroup = (group ?? r.group).trim();
      if (group == null &&
          attachTo == null &&
          st != null &&
          wantGroup.isNotEmpty &&
          Student.groupKey(st.group) != Student.groupKey(wantGroup)) {
        // His row may already carry attendance and grades: never move him to
        // another group behind the teacher's back. Say what differs and stop.
        if (mounted) {
          toast(
              context,
              'فوج ${st.fullName} في قائمتك «${st.group.isEmpty ? 'بلا فوج' : st.group}» وفي حسابه «$wantGroup». '
              'صحّح فوجه في «الطلبة» أو اطلب منه تصحيح حسابه، ثم أعد الموافقة. لم يُقبل ولم يتغير شيء.');
        }
        return;
      }
      if (st == null) {
        // A student the teacher never registered: he joins by himself, so his
        // own profile fills the row.
        final parts = r.name.trim().split(RegExp(r'\s+'));
        st = Student(
          id: '',
          regNo: r.bac,
          firstName: r.first.isNotEmpty ? r.first : parts.first,
          lastName: r.last.isNotEmpty ? r.last : parts.skip(1).join(' '),
          group: wantGroup,
          specialty: c.specialty,
          year: c.level,
        );
        await app.store.saveStudent(st);
        list.add(st);
      }
      if (group != null && st.group != wantGroup) {
        st = Student(
          id: st.id,
          regNo: st.regNo,
          firstName: st.firstName,
          lastName: st.lastName,
          group: wantGroup,
          specialty: st.specialty,
          year: st.year,
          email: st.email,
          phone: st.phone,
        );
        await app.store.saveStudent(st);
        final at0 = list.indexWhere((x) => x.id == st!.id);
        if (at0 >= 0) list[at0] = st;
      }
      final matched = st;
      if (matched.regKey != Student.regKeyOf(r.bac)) {
        // His row keeps its marks; only the number changes, to the one in his
        // account, because the rules bind his record to that number. Without
        // this his record lands under a second key and his name shows twice.
        final oldKey = matched.regKey;
        st = Student(
          id: matched.id,
          regNo: Student.regKeyOf(r.bac),
          firstName: matched.firstName,
          lastName: matched.lastName,
          group: matched.group,
          specialty: matched.specialty,
          year: matched.year,
          email: matched.email,
          phone: matched.phone,
        );
        await app.store.saveStudent(st);
        await app.store.dropRecord(_code, oldKey);
        final at = list.indexWhere((x) => x.id == matched.id);
        if (at >= 0) list[at] = st;
      }
      final fresh = st;
      // The claim is only allowed once the student has a record in the portal,
      // so write his profile there before accepting him.
      await app.store.syncStudent(
        Snapshot(
          course: c,
          students: list,
          sessions: app.view.sessions,
          attendance: app.view.attendance,
          grades: app.view.grades,
        ),
        fresh,
      );
      await app.store.approveRequest(_code, r);
      if (mounted) toast(context, 'تمت الموافقة');
    } catch (_) {
      if (mounted) {
        toast(context, 'تعذرت الموافقة. تحقق من الاتصال ثم أعد المحاولة.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
      _load();
    }
  }

  Future<void> _reject(AppState app, JoinRequest r) async {
    if (!await confirmDialog(context, 'رفض طلب ${r.name}؟ يستطيع الطالب أن يطلب من جديد.', ok: 'رفض', danger: true)) return;
    setState(() => busy = true);
    try {
      await app.store.rejectRequest(_code, r.uid);
    } catch (_) {
      if (mounted) toast(context, 'تعذر الرفض');
    } finally {
      if (mounted) setState(() => busy = false);
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Scaffold(
      appBar: AppBar(title: const Text('طلبة المقياس'), actions: [
        IconButton(tooltip: 'تحديث', icon: const Icon(Icons.refresh), onPressed: _load),
      ]),
      body: FutureBuilder<List<JoinRequest>>(
        future: future,
        builder: (c, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (app.course.portalCode.isEmpty) {
            return const _Note('انشر المقياس من الإعدادات أولاً، ثم ستصل هنا طلبات الطلبة.');
          }
          if (snap.hasError) return const _Note('تعذر تحميل الطلبات. تحقق من الاتصال ثم اضغط تحديث.');
          final list = snap.data ?? const <JoinRequest>[];
          if (list.isEmpty && joiners.isEmpty) {
            return const _Note('لا أحد في المقياس بعد. كل طالب يفتح رمز المقياس يصبح عضواً فوراً ويظهر هنا، والقبول هنا يضيفه إلى قائمتك فقط.');
          }
          final ok = [for (final r in list) if (_canApprove(app, r)) r];
          return ListView(padding: const EdgeInsets.all(14), children: [
            if (joiners.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text('انضموا برمز المقياس (${joiners.length})',
                    style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text('ليسوا في قائمتك. يرون المقياس وملفهم فقط. يمكنك إخراج أي واحد منهم.',
                    style: TextStyle(color: AppColors.muted, fontSize: 12.5)),
              ),
              for (final j in joiners) _joinerTile(app, j),
              const SizedBox(height: 6),
            ],
            if (list.isEmpty)
              const _Note('لا أحد في المقياس بعد.')
            else
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text('عضواً في المقياس (${list.length})',
                    style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
              ),
            if (ok.length > 1)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: FilledButton(
                  onPressed: busy
                      ? null
                      : () async {
                          for (final r in ok) {
                            await _approve(app, r);
                          }
                        },
                  child: Text('قبول الكل (${ok.length})'),
                ),
              ),
            for (final r in list) _tile(app, r),
          ]);
        },
      ),
    );
  }

  Widget _joinerTile(AppState app, Joiner j) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: softCard(),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(j.name.isEmpty ? 'طالب' : j.name,
                style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text('رقم التسجيل: ${j.reg}', style: numStyle(size: 13, color: AppColors.muted)),
          ]),
        ),
        OutlinedButton(
          onPressed: busy ? null : () => _removeJoiner(app, j),
          style: OutlinedButton.styleFrom(foregroundColor: AppColors.bad),
          child: const Text('إخراج'),
        ),
      ]),
    );
  }

  /// Accepts the request with a group the teacher picks himself: the student's
  /// own choice is only a claim, and after approval the group locks — changing
  /// it is the teacher's act, from «الطلبة».
  Future<void> _approveWithGroup(AppState app, JoinRequest r) async {
    final groups = _groupChoices(app, extra: r.group);
    final chosen = r.group.trim();
    var picked = groups.contains(chosen) ? chosen : (groups.isEmpty ? '' : groups.first);
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (c) => StatefulBuilder(
        builder: (c, setSheet) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Expanded(
                  child: Text('فوج ${r.name.isEmpty ? 'الطالب' : r.name}',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                ),
                IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(c, false)),
              ]),
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text('اختار «${chosen.isEmpty ? 'بلا فوج' : chosen}». اختر الفوج الذي يبقى عليه.',
                    style: TextStyle(color: AppColors.muted, fontSize: 12.5)),
              ),
              Flexible(
                child: ListView(shrinkWrap: true, children: [
                  for (final g in groups)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => setSheet(() => picked = g),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          decoration: BoxDecoration(
                            color: picked == g ? AppColors.primary.withValues(alpha: 0.10) : AppColors.surface,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                                color: picked == g ? AppColors.primary : AppColors.muted.withValues(alpha: 0.35)),
                          ),
                          child: Row(children: [
                            Expanded(
                              child: Text(g,
                                  style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: picked == g ? FontWeight.w800 : FontWeight.w600,
                                      color: picked == g ? AppColors.primary : null)),
                            ),
                            if (g == chosen)
                              Padding(
                                padding: const EdgeInsets.only(left: 8),
                                child: Text('اختاره الطالب', style: TextStyle(fontSize: 11.5, color: AppColors.muted)),
                              ),
                            if (picked == g) Icon(Icons.check_circle, size: 18, color: AppColors.primary),
                          ]),
                        ),
                      ),
                    ),
                ]),
              ),
              const SizedBox(height: 6),
              FilledButton(
                onPressed: picked.isEmpty ? null : () => Navigator.pop(c, true),
                child: const Text('قبول وتثبيت الفوج'),
              ),
            ]),
          ),
        ),
      ),
    );
    if (ok != true || !mounted) return;
    await _approve(app, r, group: picked);
  }

  /// The groups the teacher can put a student in: the module's own groups when
  /// it has them, then every group already in his roster, then the structure's.
  List<String> _groupChoices(AppState app, {String extra = ''}) {
    final out = <String>[];
    void add(String g) {
      final t = g.trim();
      if (t.isNotEmpty && !out.contains(t)) out.add(t);
    }

    add(extra);

    for (final s in app.students) {
      add(s.group);
    }
    final st = StructureSource.cached;
    if (st != null) {
      for (final g in st.groupsOf(app.course.specialtyId)) {
        add(g);
      }
    }
    if (out.isEmpty) out.add('فوج 1');
    return out;
  }

  Widget _tile(AppState app, JoinRequest r) {
    final st = _record(app, r);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: softCard(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(r.name.isEmpty ? 'طالب' : r.name, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        Text('رقم التسجيل: ${r.bac}', style: numStyle(size: 13, color: AppColors.muted)),
        const SizedBox(height: 2),
        Text(
          r.group.trim().isEmpty ? 'اختار: بلا فوج' : 'اختار الفوج: ${r.group.trim()}',
          style: TextStyle(
              color: r.group.trim().isEmpty ? AppColors.bad : AppColors.primary,
              fontSize: 13,
              fontWeight: FontWeight.w700),
        ),
        if (r.specialty.trim().isNotEmpty || r.year.trim().isNotEmpty || r.group.trim().isNotEmpty) ...[
          const SizedBox(height: 4),
          Text([
            if (r.specialty.trim().isNotEmpty) r.specialty.trim(),
            if (r.year.trim().isNotEmpty) r.year.trim(),
            if (r.group.trim().isNotEmpty) (RegExp(r'^[0-9٠-٩]+$').hasMatch(r.group.trim()) ? 'فوج ${r.group.trim()}' : r.group.trim()),
          ].join(' · '), style: TextStyle(color: AppColors.muted, fontSize: 13)),
        ],
        const SizedBox(height: 6),
        st == null
            ? (r.group.trim().isNotEmpty
                ? Text('جديد: يُضاف إلى قائمتك عند القبول',
                    style: TextStyle(color: AppColors.primary, fontSize: 13))
                : Text('رقم التسجيل غير موجود في قائمة طلبتك. لا يمكن قبوله.',
                    style: TextStyle(color: AppColors.bad, fontSize: 13)))
            : Text('في قائمتك: ${st.fullName}${st.group.isEmpty ? '' : ' · ${st.group}'}',
                style: TextStyle(color: AppColors.good, fontSize: 13)),
        if (st == null)
          for (final cand in _candidates(app, r))
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(children: [
                Expanded(
                  child: Text(
                    '${cand.fullName} · ${cand.regNo}${cand.group.isEmpty ? '' : ' · ${cand.group}'}',
                    style: TextStyle(color: AppColors.muted, fontSize: 12.5),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: busy ? null : () => _approve(app, r, attachTo: cand),
                  child: const Text('هذا نفس الطالب'),
                ),
              ]),
            ),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            flex: 2,
            child: FilledButton(
              onPressed: (busy || !_canApprove(app, r)) ? null : () => _approve(app, r),
              child: const Text('قبول'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 3,
            child: OutlinedButton(
              onPressed: busy ? null : () => _approveWithGroup(app, r),
              child: const Text('قبول وتغيير الفوج', maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ),
        ]),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton(
            onPressed: busy ? null : () => _reject(app, r),
            style: TextButton.styleFrom(foregroundColor: AppColors.bad),
            child: const Text('رفض'),
          ),
        ),
      ]),
    );
  }
}

class _Note extends StatelessWidget {
  final String text;
  const _Note(this.text);
  @override
  Widget build(BuildContext context) => EmptyState(icon: Icons.inbox_outlined, text: text);
}

