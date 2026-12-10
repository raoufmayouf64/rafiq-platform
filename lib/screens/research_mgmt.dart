import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../calc.dart';
import '../excel_io.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'rubric.dart';
import 'submissions.dart';

const kBrandGradient = LinearGradient(
  colors: [Color(0xFF06639E), Color(0xFF0A7BA6), Color(0xFF1AB5A0)],
  begin: Alignment.topRight,
  end: Alignment.bottomLeft,
);

/// Why a publish to the student portal failed, in words the teacher can act on.
String publishFailReason(Object e) {
  final t = e.toString();
  if (e is TimeoutException || t.contains('unavailable') || t.contains('network')) {
    return 'لا يوجد اتصال بالإنترنت';
  }
  if (t.contains('permission-denied')) return 'غير مصرّح، تأكد أنك داخل بحساب الأستاذ';
  if (t.contains('no portal code')) return 'فعّل بوابة الطلبة من الإعدادات أولاً';
  return 'خطأ غير متوقع';
}

/// Publishes [students]' records after a research change and checks on the
/// server that the title arrived. Returns null on success, else the reason.
Future<String?> publishResearchTo(AppState app, Course course, List<Student> students) async {
  final code = course.portalCode;
  if (code.isEmpty) return publishFailReason('no portal code');
  try {
    final snap = Snapshot(
      course: course,
      students: app.snap.students,
      sessions: app.snap.sessions,
      attendance: app.snap.attendance,
      grades: app.snap.grades,
    );
    for (final st in students) {
      if (st.regKey.isEmpty) continue;
      await app.store.syncStudent(snap, st).timeout(const Duration(seconds: 20));
    }
    for (final st in students) {
      if (st.regKey.isEmpty) continue;
      final r = Calc.researchOfStudent(snap, st.id);
      final want = (r != null && r.notified) ? r.title : '';
      final ok = await app.store.verifyPublished(code, st.regKey, want).timeout(const Duration(seconds: 15));
      if (!ok) return 'لم يُؤكَّد وصولها للسيرفر';
    }
    return null;
  } catch (e) {
    return publishFailReason(e);
  }
}

/// Publishes the teacher profile to every student record and checks one of
/// them on the server. Returns null on success, else the reason.
Future<String?> publishProfileToAll(AppState app, Course course) async {
  final code = course.portalCode;
  if (code.isEmpty) return publishFailReason('no portal code');
  try {
    final snap = Snapshot(
      course: course,
      students: app.snap.students,
      sessions: app.snap.sessions,
      attendance: app.snap.attendance,
      grades: app.snap.grades,
    );
    final all = app.snap.students.where((s) => s.regKey.isNotEmpty).toList();
    if (all.isEmpty) return null;
    for (final st in all) {
      await app.store.syncStudent(snap, st).timeout(const Duration(seconds: 20));
    }
    final ok = await app.store
        .verifyProfile(code, all.first.regKey, course.profName.trim(), course.profTitle.trim(), course.profBio.trim())
        .timeout(const Duration(seconds: 15));
    return ok ? null : 'لم يُؤكَّد وصوله للسيرفر';
  } catch (e) {
    return publishFailReason(e);
  }
}

String fmtDueShort(String d) {
  if (d.length != 10) return d;
  return '${d.substring(8, 10)}/${d.substring(5, 7)}/${d.substring(0, 4)}';
}

BoxDecoration softCard({double radius = 18}) => BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(radius),
      boxShadow: [
        BoxShadow(
          color: const Color(0xFF0F172A).withValues(alpha: 0.05),
          blurRadius: 14,
          offset: const Offset(0, 4),
        ),
      ],
    );

Widget statusPill(ResStatus s) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: statusColorOf(s).withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(s.label,
          style: TextStyle(
              color: statusColorOf(s), fontSize: 12, fontWeight: FontWeight.w700)),
    );

/// Research management. A progress card on top, quick actions, then one
/// compact expandable card per research, grouped by فوج. Marks entered here
/// (/6) flow directly into the students' grades.
class ResearchMgmtScreen extends StatefulWidget {
  const ResearchMgmtScreen({super.key});
  @override
  State<ResearchMgmtScreen> createState() => _ResearchMgmtScreenState();
}

class _ResearchMgmtScreenState extends State<ResearchMgmtScreen> {
  String? expandedId;

  List<String> _groups(AppState app) {
    final g = <String>{
      for (final st in app.students)
        if (st.group.trim().isNotEmpty) st.group.trim()
    }.toList()
      ..sort();
    return g;
  }

  /// The module's topic list: a title and an optional line each. Every group
  /// carries the whole list, one topic per student in registration order, so
  /// the sheet shows the split per group and per student before anything is
  /// saved or sent.
  Future<void> _topics(AppState app) async {
    final tCtl = [for (final t in app.course.topics) TextEditingController(text: t.title)];
    final dCtl = [for (final t in app.course.topics) TextEditingController(text: t.desc)];
    if (tCtl.isEmpty) {
      tCtl.add(TextEditingController());
      dCtl.add(TextEditingController());
    }
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setSheet) {
        final typed = [
          for (var i = 0; i < tCtl.length; i++)
            if (tCtl[i].text.trim().isNotEmpty)
              Topic(title: tCtl[i].text.trim(), desc: dCtl[i].text.trim())
        ];
        final groups = Calc.groupsOf(app.snap);
        final gkeys = groups.keys.toList()..sort();

        /// One line per team: its members, then the topic it takes.
        String teamLine(List<List<Student>> teams, int i) {
          final ti = Calc.teamTopicIndex(i, typed.length);
          final shared = Calc.teamsOnTopic(teams, typed.length, ti);
          final t = typed[ti].title;
          return shared > 1 ? '$t · مشترك بين $shared فريق' : t;
        }

        return Padding(
          padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(ctx).viewInsets.bottom),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.9),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Text('مواضيع البحث', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text('اكتب المواضيع مرة واحدة. كل فوج يأخذ القائمة كاملة، ويأخذ كل فريق من ثلاثة موضوعاً واحداً بالترتيب.',
                  style: TextStyle(color: AppColors.muted, fontSize: 13)),
              const SizedBox(height: 10),
              Flexible(
                // A plain Column inside the scroll view, so every topic field
                // exists in the tree while the sheet is open.
                child: SingleChildScrollView(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(color: AppColors.soft, borderRadius: BorderRadius.circular(12)),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('الأفواج: ${gkeys.length} · المواضيع: ${typed.length}',
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 6),
                      Text(
                        typed.isEmpty
                            ? 'أضف موضوعاً واحداً على الأقل ثم وزّعه على الطلبة.'
                            : 'إن زادت فرق فوج على المواضيع عادت القائمة إلى أول موضوع فيشتغله أكثر من فريق، وإن زادت المواضيع بقيت الزائدة بلا فريق في ذلك الفوج. الفريق ثلاثة، وآخر فريق اثنان، والطالب الزائد وحده ينضم إلى الفريق الذي قبله.',
                        style: TextStyle(
                            fontSize: 12, color: typed.isEmpty ? AppColors.bad : AppColors.muted, height: 1.5),
                      ),
                      if (typed.isNotEmpty && gkeys.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        for (final g in gkeys) ...[
                          Row(children: [
                            Text(g, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                            const SizedBox(width: 6),
                            Text('${groups[g]!.length} طالب · ${Calc.teamsOf(groups[g]!).length} فريق',
                                style: TextStyle(fontSize: 11.5, color: AppColors.muted)),
                          ]),
                          for (var ti = 0; ti < Calc.teamsOf(groups[g]!).length; ti++)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                SizedBox(
                                  width: 128,
                                  child: Text(
                                      [for (final st in Calc.teamsOf(groups[g]!)[ti]) st.fullName].join('، '),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(fontSize: 11, color: AppColors.muted)),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(teamLine(Calc.teamsOf(groups[g]!), ti),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 11.5)),
                                ),
                              ]),
                            ),
                          const SizedBox(height: 8),
                        ],
                      ],
                    ]),
                  ),
                  for (var i = 0; i < tCtl.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Expanded(
                          child: Column(children: [
                            TextField(
                              key: ValueKey('topic-$i'),
                              controller: tCtl[i],
                              onChanged: (_) => setSheet(() {}),
                              decoration: InputDecoration(
                                  isDense: true, prefixText: '${i + 1}.  ', hintText: 'عنوان الموضوع ${i + 1}'),
                            ),
                            const SizedBox(height: 6),
                            TextField(
                              key: ValueKey('topic-desc-$i'),
                              controller: dCtl[i],
                              onChanged: (_) => setSheet(() {}),
                              decoration: const InputDecoration(isDense: true, hintText: 'وصف قصير (اختياري)'),
                            ),
                          ]),
                        ),
                        IconButton(
                          tooltip: 'حذف',
                          onPressed: () => setSheet(() {
                            tCtl.removeAt(i);
                            dCtl.removeAt(i);
                          }),
                          icon: Icon(Icons.delete_outline, size: 20, color: AppColors.muted),
                        ),
                      ]),
                    ),
                  TextButton.icon(
                    key: const ValueKey('topic-add'),
                    onPressed: () => setSheet(() {
                      tCtl.add(TextEditingController());
                      dCtl.add(TextEditingController());
                    }),
                    icon: const Icon(Icons.add),
                    label: const Text('أضف موضوعاً'),
                  ),
                ]),
                ),
              ),
              const SizedBox(height: 10),
              Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
                const SizedBox(width: 8),
                FilledButton(
                  key: const ValueKey('topic-save'),
                  onPressed: typed.isEmpty
                      ? null
                      : () async {
                          final list = typed;
                          final course = app.course.copyWith(
                              topics: list, researchTitles: [for (final t in list) t.title]);
                          Navigator.pop(ctx);
                          final started = app.course.researches
                              .any((r) => r.mark != null || r.status != ResStatus.notStarted);
                          if (started) {
                            final ok = await confirmDialog(
                                context,
                                'سيُعاد توزيع المواضيع على كل الأفواج (${gkeys.length}) بعد الحفظ. '
                                'العلامات المسجّلة تبقى كما هي، والعناوين تُحدَّث.',
                                ok: 'أعد التوزيع');
                            if (!ok || !mounted) return;
                          }
                          final snap = Snapshot(
                            course: course,
                            students: app.snap.students,
                            sessions: app.snap.sessions,
                            attendance: app.snap.attendance,
                            grades: app.snap.grades,
                          );
                          app.store.saveCourse(course.copyWith(researches: Calc.distributeResearches(snap)));
                          toast(context, 'حُفظت ${list.length} مواضيع ووُزِّعت على ${gkeys.length} فوج');
                        },
                  child: const Text('حفظ وتوزيع'),
                ),
              ]),
            ]),
          ),
        );
      }),
    );
  }

  /// One line per student under his group: the map the teacher asked for.
  Widget _mapCard(AppState app) {
    final topics = app.course.topics;
    final groups = Calc.groupsOf(app.snap);
    final gkeys = groups.keys.toList()..sort();
    String teamLine(List<List<Student>> teams, int i) {
      final ti = Calc.teamTopicIndex(i, topics.length);
      final shared = Calc.teamsOnTopic(teams, topics.length, ti);
      final t = topics[ti].title;
      return shared > 1 ? '$t · مشترك بين $shared فريق' : t;
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: softCard(radius: 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.map_outlined, size: 18, color: AppColors.primary),
          const SizedBox(width: 6),
          const Text('خريطة التوزيع', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          const Spacer(),
          Text('${topics.length} موضوعاً · ${gkeys.length} فوج',
              style: TextStyle(color: AppColors.muted, fontSize: 11.5)),
        ]),
        const SizedBox(height: 10),
        for (final g in gkeys) ...[
          Row(children: [
            Text(g, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
            const SizedBox(width: 6),
            Text('${groups[g]!.length} طالب · ${Calc.teamsOf(groups[g]!).length} فريق',
                style: TextStyle(fontSize: 11, color: AppColors.muted)),
          ]),
          for (var ti = 0; ti < Calc.teamsOf(groups[g]!).length; ti++)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(
                  width: 128,
                  child: Text([for (final st in Calc.teamsOf(groups[g]!)[ti]) st.fullName].join('، '),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11, color: AppColors.muted)),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(teamLine(Calc.teamsOf(groups[g]!), ti),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11.5)),
                ),
              ]),
            ),
          const SizedBox(height: 8),
        ],
      ]),
    );
  }

  Future<void> _distribute(AppState app) async {
    final topics = app.course.topics;
    if (topics.isEmpty) {
      toast(context, 'أضف مواضيع البحث أولاً');
      await _topics(app);
      return;
    }
    if (app.students.isEmpty) {
      toast(context, 'لا يوجد طلبة لتوزيع المواضيع عليهم');
      return;
    }
    final groups = _groups(app);
    final ok = await confirmDialog(
        context,
        'توزيع ${topics.length} موضوعاً على ${groups.length} فوج؟ '
        'البحوث التي بدأت أو قُيِّمت تبقى كما هي، وغيرها يُعاد توزيعها.',
        ok: 'وزّع');
    if (!ok || !mounted) return;
    final list = Calc.distributeResearches(app.snap);
    app.store.saveCourse(app.course.copyWith(researches: list));
    toast(context, 'تم التوزيع، يمكنك تعديل أي بحث يدوياً');
  }

  Future<void> _notify(AppState app) async {
    final withTeam = app.course.researches.where((r) => r.studentIds.isNotEmpty).toList();
    if (withTeam.isEmpty) {
      toast(context, 'لا توجد بحوث لإرسالها');
      return;
    }
    final groups = _groups(app).where((g) => withTeam.any((r) => r.group == g)).toList();
    final pick = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.surface,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: Text('إرسال إشعار بالعناوين', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text('يظهر لكل طالب عنوان بحثه في بوابته.',
                style: TextStyle(color: AppColors.muted, fontSize: 13)),
          ),
          ListTile(
            key: const ValueKey('notify-all'),
            leading: Icon(Icons.send_outlined, color: AppColors.primary),
            title: Text('كل الأفواج (${withTeam.length} بحث)'),
            onTap: () => Navigator.pop(ctx, '*'),
          ),
          for (final g in groups)
            ListTile(
              key: ValueKey('notify-$g'),
              leading: Icon(Icons.groups_outlined, color: AppColors.primary),
              title: Text('$g (${withTeam.where((r) => r.group == g).length} بحث)'),
              onTap: () => Navigator.pop(ctx, g),
            ),
        ]),
      ),
    );
    if (pick == null || !mounted) return;
    final list = [
      for (final r in app.course.researches)
        (r.studentIds.isNotEmpty && (pick == '*' || r.group == pick))
            ? r.copyWith(notified: true)
            : r
    ];
    final course = app.course.copyWith(researches: list);
    app.store.saveCourse(course);
    try {
      final n = await app.store
          .syncPortal(Snapshot(
            course: course,
            students: app.snap.students,
            sessions: app.snap.sessions,
            attendance: app.snap.attendance,
            grades: app.snap.grades,
          ))
          .timeout(const Duration(seconds: 30));
      // Read one title back from the server before saying it arrived.
      final sent = list.where((r) => r.notified && r.studentIds.isNotEmpty).toList();
      String? bad;
      if (sent.isNotEmpty) {
        final st = app.snap.students.where((x) => x.id == sent.first.studentIds.first && x.regKey.isNotEmpty).toList();
        if (st.isNotEmpty) {
          final ok = await app.store
              .verifyPublished(course.portalCode, st.first.regKey, sent.first.title)
              .timeout(const Duration(seconds: 15));
          if (!ok) bad = 'لم يُؤكَّد وصولها للسيرفر';
        }
      }
      if (!mounted) return;
      toast(context, bad == null ? 'وصلت العناوين إلى $n طالب' : 'لم تصل العناوين: $bad. أعد المحاولة');
    } catch (e) {
      if (!mounted) return;
      toast(context, 'لم تصل العناوين: ${publishFailReason(e)}. أعد المحاولة');
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final rs = app.course.researches;
    final groups = <String>{
      ..._groups(app),
      for (final r in rs)
        if (r.group.trim().isNotEmpty) r.group.trim()
    }.where((g) => rs.any((r) => r.group.trim() == g)).toList()
      ..sort();
    final done = rs.where((r) => r.status == ResStatus.submitted || r.status == ResStatus.graded).length;
    final progress = rs.isEmpty ? 0.0 : done / rs.length;

    return Scaffold(
      backgroundColor: AppColors.soft,
      appBar: AppBar(
        title: const Text('إدارة البحوث'),
        actions: [
          IconButton(
            tooltip: 'تصدير Excel',
            icon: const Icon(Icons.file_download_outlined),
            onPressed: () => shareBytes(researchesXlsx(app.snap), 'researches.xlsx'),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _editResearch(context, app, _groups(app)),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('بحث جديد'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(gradient: kBrandGradient, borderRadius: BorderRadius.circular(22)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('نسبة الإنجاز', style: TextStyle(color: Colors.white70, fontSize: 13)),
                    const SizedBox(height: 4),
                    Text('${(progress * 100).round()}%',
                        style: const TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.w700)),
                  ]),
                ),
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text('$done من ${rs.length}',
                      style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700)),
                  const Text('سُلّم أو قُيِّم', style: TextStyle(color: Colors.white70, fontSize: 12)),
                ]),
              ]),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 7,
                  backgroundColor: Colors.white.withValues(alpha: 0.25),
                  valueColor: const AlwaysStoppedAnimation(Colors.white),
                ),
              ),
              const SizedBox(height: 14),
              Row(children: [
                for (final st in ResStatus.values) ...[
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(children: [
                        Text('${rs.where((r) => r.status == st).length}',
                            style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700)),
                        Text(st.label, style: const TextStyle(color: Colors.white70, fontSize: 10.5)),
                      ]),
                    ),
                  ),
                  if (st != ResStatus.values.last) const SizedBox(width: 8),
                ],
              ]),
            ]),
          ),
          const SizedBox(height: 14),
          Wrap(spacing: 8, runSpacing: 8, children: [
            _action(const ValueKey('act-titles'), Icons.list_alt_outlined, 'مواضيع البحث',
                () => _topics(app)),
            _action(const ValueKey('act-rubric'), Icons.rule_outlined, 'معايير التقييم',
                () => showRubricEditSheet(context, app)),
            _action(const ValueKey('act-subs'), Icons.picture_as_pdf_outlined, 'تسليمات PDF',
                () => pushApp(context, const SubmissionsScreen())),
            _action(const ValueKey('act-distribute'), Icons.auto_awesome_outlined, 'توزيع تلقائي',
                () => _distribute(app)),
            _action(const ValueKey('act-notify'), Icons.notifications_active_outlined,
                'إرسال إشعار بالعناوين', () => _notify(app)),
          ]),
          if (app.course.topics.isNotEmpty && _groups(app).isNotEmpty) ...[
            const SizedBox(height: 14),
            _mapCard(app),
          ],
          if (rs.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: EmptyState(
                icon: Icons.assignment_outlined,
                text: 'لا توجد بحوث بعد.\nأضف العناوين ثم اختر توزيع تلقائي، أو أضف بحثاً يدوياً.',
              ),
            ),
          for (final g in groups) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 22, 4, 10),
              child: Row(children: [
                Text(g, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                const SizedBox(width: 8),
                Text('${rs.where((r) => r.group.trim() == g).length}',
                    style: TextStyle(color: AppColors.muted, fontSize: 13)),
              ]),
            ),
            for (final r in rs.where((r) => r.group.trim() == g))
              _ResearchRow(
                key: ValueKey('row-${r.id}'),
                research: r,
                open: expandedId == r.id,
                onToggle: () => setState(() => expandedId = expandedId == r.id ? null : r.id),
                groups: _groups(app),
              ),
          ],
          if (rs.any((r) => r.group.trim().isEmpty)) ...[
            const Padding(
              padding: EdgeInsets.fromLTRB(4, 22, 4, 10),
              child: Text('بدون فوج', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            ),
            for (final r in rs.where((r) => r.group.trim().isEmpty))
              _ResearchRow(
                key: ValueKey('row-${r.id}'),
                research: r,
                open: expandedId == r.id,
                onToggle: () => setState(() => expandedId = expandedId == r.id ? null : r.id),
                groups: _groups(app),
              ),
          ],
        ],
      ),
    );
  }

  Widget _action(Key key, IconData icon, String label, VoidCallback onTap) => OutlinedButton.icon(
        key: key,
        onPressed: onTap,
        icon: Icon(icon, size: 18),
        label: Text(label),
        style: OutlinedButton.styleFrom(
          backgroundColor: AppColors.surface,
          foregroundColor: AppColors.primary,
          side: BorderSide(color: AppColors.border),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        ),
      );
}

class _ResearchRow extends StatefulWidget {
  final Research research;
  final bool open;
  final VoidCallback onToggle;
  final List<String> groups;
  const _ResearchRow({super.key, required this.research, required this.open, required this.onToggle, required this.groups});

  @override
  State<_ResearchRow> createState() => _ResearchRowState();
}

class _ResearchRowState extends State<_ResearchRow> {
  late final TextEditingController markCtl;

  @override
  void initState() {
    super.initState();
    final m = widget.research.mark;
    markCtl = TextEditingController(
        text: m == null ? '' : (m == m.roundToDouble() ? m.toInt().toString() : '$m'));
  }

  @override
  void dispose() {
    markCtl.dispose();
    super.dispose();
  }

  void _saveMark(AppState app) {
    final t = markCtl.text.trim().replaceAll(',', '.');
    final v = t.isEmpty ? null : double.tryParse(t);
    if (t.isNotEmpty && (v == null || v < 0 || v > 6)) {
      toast(context, 'العلامة بين 0 و 6');
      return;
    }
    applyResearchMark(app, widget.research, v);
    toast(context, v == null ? 'تم مسح العلامة' : 'تم حفظ العلامة وتمريرها إلى النقاط');
  }

  void _setStatus(AppState app, ResStatus s) {
    final r = widget.research;
    app.store.saveCourse(app.course.copyWith(researches: [
      for (final x in app.course.researches) x.id == r.id ? r.copyWith(status: s) : x
    ]));
  }

  Future<void> _delete(AppState app) async {
    final ok = await confirmDialog(context, 'حذف بحث «${widget.research.title}»؟', ok: 'حذف', danger: true);
    if (!ok || !mounted) return;
    app.store.saveCourse(app.course.copyWith(researches: [
      for (final x in app.course.researches)
        if (x.id != widget.research.id) x
    ]));
    toast(context, 'تم حذف البحث');
  }

  @override
  Widget build(BuildContext context) {
    final app = context.read<AppState>();
    final r = widget.research;
    final open = widget.open;
    final byId = {for (final st in app.students) st.id: st};
    final team = r.studentIds.map((id) => byId[id]?.fullName ?? '').where((n) => n.isNotEmpty).toList();
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: softCard(radius: 16),
      child: Column(children: [
        InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: widget.onToggle,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(color: statusColorOf(r.status), shape: BoxShape.circle),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(r.title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 3),
                  Text(
                    [
                      if (team.isNotEmpty) team.length == 1 ? team.first : 'فريق من ${team.length}',
                      if (r.due.isNotEmpty) 'التسليم ${fmtDueShort(r.due)}',
                    ].join(' · '),
                    style: TextStyle(color: AppColors.muted, fontSize: 12.5),
                  ),
                ]),
              ),
              if (r.notified)
                Padding(
                  padding: EdgeInsetsDirectional.only(end: 6),
                  child: Icon(Icons.mark_email_read_outlined, size: 18, color: AppColors.good),
                ),
              statusPill(r.status),
              const SizedBox(width: 6),
              Icon(open ? Icons.expand_less : Icons.expand_more, color: AppColors.muted, size: 22),
            ]),
          ),
        ),
        if (open) ...[
          Divider(height: 1, color: AppColors.border),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (team.length > 1)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text('الفريق: ${team.join('، ')}',
                      style: TextStyle(color: AppColors.muted, fontSize: 13)),
                ),
                            Text('الحالة',
                  style: TextStyle(fontSize: 12.5, color: AppColors.muted, fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final s in ResStatus.values)
                  GestureDetector(
                    key: ValueKey('st-${r.id}-${s.name}'),
                    onTap: () => _setStatus(app, s),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                      decoration: BoxDecoration(
                        color: s == r.status ? statusColorOf(s).withValues(alpha: 0.12) : AppColors.surface,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: s == r.status ? statusColorOf(s) : AppColors.border),
                      ),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        if (s == r.status) ...[
                          Icon(Icons.check, size: 14, color: statusColorOf(s)),
                          const SizedBox(width: 4),
                        ],
                        Text(s.label,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: s == r.status ? statusColorOf(s) : AppColors.muted,
                            )),
                      ]),
                    ),
                  ),
              ]),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                key: ValueKey('rubric-${r.id}'),
                onPressed: () => showRubricGradeSheet(context, app, r),
                icon: const Icon(Icons.rule_outlined, size: 18),
                label: Text(hasFractionalScores(r) ? 'مراجعة التقييم بالمعايير' : rubricTotal(r.scores) == null ? 'تقييم بالمعايير' : 'تقييم بالمعايير (${Calc.fmt(rubricTotal(r.scores))} / 6)'),
              ),
              if (hasFractionalScores(r))
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text('يحتاج مراجعة: تقييم بنصف نقطة من نسخة سابقة. العلامة الحالية لم تتغير.',
                      key: ValueKey('review-${r.id}'), style: TextStyle(color: AppColors.warn, fontSize: 13)),
                ),
              const SizedBox(height: 8),
              Row(children: [
                SizedBox(
                  width: 104,
                  child: TextField(
                    key: ValueKey('mark-${r.id}'),
                    controller: markCtl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      hintText: 'العلامة',
                      suffixText: '/6',
                      isDense: true,
                      filled: true,
                      fillColor: AppColors.soft,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  key: ValueKey('save-mark-${r.id}'),
                  onPressed: () => _saveMark(app),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text('حفظ'),
                ),
                const Spacer(),
                IconButton(
                    tooltip: 'تعديل',
                    onPressed: () => _editResearch(context, app, widget.groups, existing: r),
                    icon: const Icon(Icons.edit_outlined, size: 20)),
                IconButton(
                    tooltip: 'حذف',
                    onPressed: () => _delete(app),
                    icon: Icon(Icons.delete_outline, size: 20, color: AppColors.bad)),
              ]),
            ]),
          ),
        ],
      ]),
    );
  }
}

/// Add or edit a research in a bottom sheet.
Future<void> _editResearch(BuildContext context, AppState app, List<String> groups,
    {Research? existing}) async {
  final titleCtl = TextEditingController(text: existing?.title ?? '');
  String group = existing?.group ?? (groups.isNotEmpty ? groups.first : '');
  ResStatus status = existing?.status ?? ResStatus.notStarted;
  String due = existing?.due ?? '';
  final selected = <String>{...?existing?.studentIds};
  final key = GlobalKey<FormState>();

  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheet) {
        final teamStudents = [
          for (final st in app.students)
            if (st.group.trim() == group) st,
        ];
        return Padding(
          padding: EdgeInsets.fromLTRB(
              16, 16, 16, 16 + MediaQuery.of(ctx).viewInsets.bottom),
          child: Form(
            key: key,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(existing == null ? 'بحث جديد' : 'تعديل البحث',
                      style: const TextStyle(
                          fontSize: 17, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: titleCtl,
                    decoration:
                        const InputDecoration(labelText: 'عنوان البحث'),
                    validator: (v) =>
                        (v ?? '').trim().isEmpty ? 'أدخل العنوان' : null,
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    key: ValueKey('group-$group'),
                    initialValue: group.isEmpty ? null : group,
                    decoration: const InputDecoration(labelText: 'الفوج'),
                    items: [
                      for (final g in groups)
                        DropdownMenuItem(value: g, child: Text(g)),
                    ],
                    onChanged: (g) => setSheet(() {
                      group = g ?? group;
                      selected.removeWhere(
                          (id) => !teamStudents.any((st) => st.id == id));
                    }),
                  ),
                  const SizedBox(height: 10),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Text('الفريق (طالب واحد أو أكثر)',
                        style: TextStyle(
                            color: AppColors.muted,
                            fontSize: 13,
                            fontWeight: FontWeight.w600)),
                  ),
                  if (teamStudents.isEmpty)
                    Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Text('لا يوجد طلبة في هذا الفوج',
                          style: TextStyle(
                              color: AppColors.muted, fontSize: 13)),
                    )
                  else
                    for (final st in teamStudents)
                      CheckboxListTile(
                        key: ValueKey('pick-${st.id}'),
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(st.fullName,
                            style: const TextStyle(fontSize: 14)),
                        value: selected.contains(st.id),
                        onChanged: (v) => setSheet(() => v == true
                            ? selected.add(st.id)
                            : selected.remove(st.id)),
                      ),
                  const SizedBox(height: 6),
                  Row(children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const ValueKey('due-pick'),
                        icon: const Icon(Icons.event, size: 18),
                        label: Text(due.isEmpty
                            ? 'تاريخ التسليم (اختياري)'
                            : 'التسليم: $due'),
                        onPressed: () async {
                          final now = DateTime.now();
                          final d = await showDatePicker(
                            context: ctx,
                            initialDate: now,
                            firstDate: DateTime(now.year - 1),
                            lastDate: DateTime(now.year + 2),
                          );
                          if (d != null) {
                            setSheet(() => due =
                                '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}');
                          }
                        },
                      ),
                    ),
                    if (due.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      IconButton(
                        tooltip: 'مسح التاريخ',
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: () => setSheet(() => due = ''),
                      ),
                    ],
                  ]),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<ResStatus>(
                    key: ValueKey('sheet-status-$status'),
                    initialValue: status,
                    decoration: const InputDecoration(labelText: 'الحالة'),
                    items: [
                      for (final s in ResStatus.values)
                        DropdownMenuItem(value: s, child: Text(s.label)),
                    ],
                    onChanged: (s) => setSheet(() => status = s ?? status),
                  ),
                  const SizedBox(height: 16),
                  Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('إلغاء'),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      key: const ValueKey('save-research'),
                      onPressed: () async {
                        if (!key.currentState!.validate()) return;
                        final base = existing ??
                            Research(
                              id: 'r${DateTime.now().microsecondsSinceEpoch}',
                              title: '',
                            );
                        final updated = base.copyWith(
                          title: titleCtl.text.trim(),
                          group: group,
                          studentIds: selected.toList(),
                          due: due,
                          status: status,
                          // A title set by hand reaches the student at once.
                          notified: selected.isNotEmpty && app.course.portalCode.isNotEmpty ? true : base.notified,
                        );
                        final list = [
                          for (final x in app.course.researches)
                            if (existing == null || x.id != existing.id) x,
                          updated,
                        ];
                        final course = app.course.copyWith(researches: list);
                        app.store.saveCourse(course);
                        final touched = {...selected, ...?existing?.studentIds};
                        final who = [for (final st in app.snap.students) if (touched.contains(st.id)) st];
                        final live = app.course.portalCode.isNotEmpty && who.isNotEmpty;
                        if (ctx.mounted) {
                          Navigator.pop(ctx);
                          toast(
                              context,
                              existing == null
                                  ? 'تمت إضافة البحث'
                                  : 'تم حفظ التعديل');
                        }
                        if (live) {
                          final why = await publishResearchTo(app, course, who);
                          if (context.mounted) {
                            toast(context, why == null ? 'وصل العنوان إلى الطالب' : 'لم يصل العنوان للطالب: $why. استعمل زر الإرسال لإعادة المحاولة');
                          }
                        }
                      },
                      child: Text(existing == null ? 'إضافة' : 'حفظ'),
                    ),
                  ]),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}
