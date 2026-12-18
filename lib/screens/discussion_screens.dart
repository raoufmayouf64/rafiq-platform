import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../discussion.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'chat_screens.dart' show TeacherInbox;

String _hhmm(int at) {
  final d = DateTime.fromMillisecondsSinceEpoch(at);
  String two(int v) => v.toString().padLeft(2, '0');
  final now = DateTime.now();
  final same = d.year == now.year && d.month == now.month && d.day == now.day;
  return same ? '${two(d.hour)}:${two(d.minute)}' : '${two(d.day)}/${two(d.month)} ${two(d.hour)}:${two(d.minute)}';
}

/// One module's shared space: the module's teacher and every student of that
/// module in a single thread. Both sides open the same screen.
class SpaceScreen extends StatefulWidget {
  final String code;
  final String title;
  final bool asTeacher;

  /// The student's registration number. Empty on the teacher's side.
  final String reg;
  final String studentName;

  /// The thread's backend and the reader's identity. Both are left null in the
  /// app, where the screen uses the live discussion and the signed-in account;
  /// they exist so the screen can be rendered or tested without a login.
  final DiscussionSource? source;
  final String? uid;
  const SpaceScreen({
    super.key,
    required this.code,
    required this.title,
    required this.asTeacher,
    this.reg = '',
    this.studentName = '',
    this.source,
    this.uid,
  });

  @override
  State<SpaceScreen> createState() => _SpaceScreenState();
}

class _SpaceScreenState extends State<SpaceScreen> {
  final input = TextEditingController();
  final scroll = ScrollController();
  bool sending = false;
  String? joinError;
  /// Bumped by «عاود المحاولة» so the thread is subscribed again.
  int attempt = 0;

  DiscussionSource get _source => widget.source ?? discussionSource;
  String get _uid => widget.uid ?? FirebaseAuth.instance.currentUser?.uid ?? '';
  String get _myName => widget.asTeacher
      ? 'الأستاذ'
      : (widget.studentName.trim().isEmpty ? 'طالب' : widget.studentName.trim());

  @override
  void initState() {
    super.initState();
    if (!widget.asTeacher && widget.reg.trim().isNotEmpty) {
      // Register this student in the module's space so the thread is open to
      // exactly the people of this module. Best effort: a failure here shows
      // as an empty thread, never as a broken screen.
      _source
          .join(widget.code, uid: _uid, reg: widget.reg, name: _myName)
          .catchError((Object _) {});
    }
  }

  @override
  void dispose() {
    input.dispose();
    scroll.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final t = input.text.trim();
    if (t.isEmpty || sending) return;
    setState(() => sending = true);
    try {
      await _source
          .send(widget.code, t, asTeacher: widget.asTeacher, uid: _uid, name: _myName)
          .timeout(const Duration(seconds: 20));
      input.clear();
    } catch (_) {
      if (mounted) toast(context, 'لم تصل الرسالة. تأكد من الإنترنت وأعد المحاولة');
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis),
          Text('فضاء النقاش', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.muted)),
        ]),
        actions: [
          if (widget.asTeacher)
            IconButton(
              tooltip: 'الرسائل الخاصة مع الطلبة',
              icon: const Icon(Icons.mark_chat_unread_outlined),
              onPressed: () => pushApp(context, const TeacherInbox()),
            ),
        ],
      ),
      body: StreamBuilder<List<DiscussionMsg>>(
        key: ValueKey('space-stream-$attempt'),
        stream: _source.watch(widget.code),
        builder: (c, snap) {
          if (snap.hasError) {
            return EmptyState(
              icon: Icons.cloud_off_outlined,
              text: 'تعذر تحميل النقاش. تحقق من الاتصال بالإنترنت.',
              action: 'عاود المحاولة',
              onAction: () => setState(() => attempt++),
            );
          }
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final msgs = snap.data!;
          if (msgs.isEmpty) {
            return Column(children: [
              const Expanded(
                child: EmptyState(
                    icon: Icons.forum_outlined, text: 'لا نقاش بعد. أول رسالة هنا يراها الأستاذ وكل طلبة المقياس.'),
              ),
              _composer(),
            ]);
          }
          return Column(children: [
            Expanded(
              child: ListView.builder(
                controller: scroll,
                reverse: true,
                padding: const EdgeInsets.all(14),
                itemCount: msgs.length,
                itemBuilder: (c, i) {
                  final m = msgs[msgs.length - 1 - i];
                  final mine = m.uid == _uid;
                  final who = m.byTeacher ? 'الأستاذ' : (m.name.trim().isEmpty ? 'طالب' : m.name);
                  return Align(
                    alignment: mine ? AlignmentDirectional.centerStart : AlignmentDirectional.centerEnd,
                    child: Container(
                      key: ValueKey('space-${m.at}'),
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      constraints: BoxConstraints(maxWidth: MediaQuery.of(c).size.width * 0.78),
                      decoration: BoxDecoration(
                        color: mine ? AppColors.primary.withValues(alpha: 0.14) : AppColors.surface,
                        border: Border.all(color: mine ? AppColors.primary.withValues(alpha: 0.3) : AppColors.border),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(who,
                            textAlign: TextAlign.start,
                            style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: m.byTeacher ? AppColors.primary : AppColors.muted)),
                        const SizedBox(height: 2),
                        Text(m.text, textAlign: TextAlign.start, style: const TextStyle(fontSize: 15, height: 1.4)),
                        const SizedBox(height: 3),
                        Text(_hhmm(m.at), textAlign: TextAlign.start, style: TextStyle(fontSize: 11, color: AppColors.muted)),
                      ]),
                    ),
                  );
                },
              ),
            ),
            _composer(),
          ]);
        },
      ),
    );
  }

  Widget _composer() => SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
          decoration: BoxDecoration(
            color: AppColors.surface,
            border: Border(top: BorderSide(color: AppColors.border)),
            boxShadow: AppColors.cardShadow,
          ),
          child: Row(children: [
            Expanded(
              child: TextField(
                key: const ValueKey('space-input'),
                controller: input,
                minLines: 1,
                maxLines: 4,
                maxLength: kSpaceMaxLen,
                buildCounter: (_, {required currentLength, required isFocused, maxLength}) => null,
                decoration: const InputDecoration(hintText: 'اكتب في فضاء النقاش...'),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              key: const ValueKey('space-send'),
              onPressed: sending ? null : _send,
              icon: const Icon(Icons.send_rounded),
            ),
          ]),
        ),
      );
}

/// The teacher's way into the shared spaces: one row per module he teaches.
class SpaceModulesScreen extends StatefulWidget {
  const SpaceModulesScreen({super.key});
  @override
  State<SpaceModulesScreen> createState() => _SpaceModulesScreenState();
}

class _SpaceModulesScreenState extends State<SpaceModulesScreen> {
  List<ModuleInfo>? list;
  bool failed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    try {
      final l = await context.read<AppState>().listModules().timeout(const Duration(seconds: 20));
      if (mounted) {
        setState(() {
          list = l;
          failed = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          failed = true;
          list ??= const [];
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('فضاء النقاش'),
        actions: [
          IconButton(
            tooltip: 'الرسائل الخاصة مع الطلبة',
            icon: const Icon(Icons.mark_chat_unread_outlined),
            onPressed: () => pushApp(context, const TeacherInbox()),
          ),
        ],
      ),
      body: list == null
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: list!.isEmpty
                  ? ListView(children: [
                      const SizedBox(height: 80),
                      EmptyState(
                          icon: failed ? Icons.cloud_off_outlined : Icons.forum_outlined,
                          text: failed ? 'تعذر تحميل المقاييس. اسحب للتحديث.' : 'لا مقاييس بعد. أنشئ مقياسًا أولاً.'),
                    ])
                  : ListView.separated(
                      padding: const EdgeInsets.all(14),
                      itemCount: list!.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (c, i) {
                        final m = list![i];
                        return Material(
                          color: AppColors.surface,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                            side: BorderSide(color: AppColors.border),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: ListTile(
                            key: ValueKey('space-module-${m.code}'),
                            leading: CircleAvatar(
                              backgroundColor: AppColors.primary.withValues(alpha: 0.14),
                              child: Icon(Icons.forum_outlined, color: AppColors.primary),
                            ),
                            title: Text(m.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                            subtitle: Text('${m.subtitle.isEmpty ? '' : '${m.subtitle} · '}${m.students} طالب',
                                maxLines: 1, overflow: TextOverflow.ellipsis),
                            trailing: const Icon(Icons.chevron_left),
                            onTap: () => pushApp(context, SpaceScreen(code: m.code, title: m.title, asTeacher: true)),
                          ),
                        );
                      },
                    ),
            ),
    );
  }
}
