import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app_state.dart';
import '../chat.dart';
import '../theme.dart';
import '../widgets.dart';

String _seenKey(String code, String reg) => 'chat_seen_${code}_$reg';

Future<int> chatSeenAt(String code, String reg) async {
  try {
    return (await SharedPreferences.getInstance()).getInt(_seenKey(code, reg)) ?? 0;
  } catch (_) {
    return 0;
  }
}

Future<void> _markSeen(String code, String reg, int at) async {
  try {
    final p = await SharedPreferences.getInstance();
    if ((p.getInt(_seenKey(code, reg)) ?? 0) < at) await p.setInt(_seenKey(code, reg), at);
  } catch (_) {}
}

/// True when the last message of [t] came from the other side and is newer
/// than what this phone has already opened.
bool chatUnread(ChatThread? t, int seen, {required bool asTeacher}) =>
    t != null && t.lastFrom == (asTeacher ? 's' : 't') && t.lastAt > seen;

String _hhmm(int at) {
  final d = DateTime.fromMillisecondsSinceEpoch(at);
  String two(int v) => v.toString().padLeft(2, '0');
  final now = DateTime.now();
  final same = d.year == now.year && d.month == now.month && d.day == now.day;
  return same ? '${two(d.hour)}:${two(d.minute)}' : '${two(d.day)}/${two(d.month)} ${two(d.hour)}:${two(d.minute)}';
}

/// One conversation. The student sees the teacher on the other side; the
/// teacher sees the student.
class ChatScreen extends StatefulWidget {
  final String code, reg;
  final String title;
  /// Name stored on the thread (the student's name).
  final String studentName;
  final bool asTeacher;
  const ChatScreen({super.key, required this.code, required this.reg, required this.title, required this.studentName, required this.asTeacher});
  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final input = TextEditingController();
  final scroll = ScrollController();
  bool sending = false;
  List<ChatMsg> msgs = const [];
  Object? error;
  StreamSubscription<List<ChatMsg>>? sub;

  @override
  void initState() {
    super.initState();
    sub = chatSource.messages(widget.code, widget.reg).listen((l) {
      if (!mounted) return;
      setState(() {
        msgs = l;
        error = null;
      });
      if (l.isNotEmpty) _markSeen(widget.code, widget.reg, l.last.at);
    }, onError: (Object e) {
      if (mounted) setState(() => error = e);
    });
  }

  @override
  void dispose() {
    sub?.cancel();
    input.dispose();
    scroll.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final t = input.text.trim();
    if (t.isEmpty || sending) return;
    setState(() => sending = true);
    try {
      await chatSource
          .send(widget.code, widget.reg, widget.studentName, t, fromTeacher: widget.asTeacher)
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
    final mine = widget.asTeacher ? 't' : 's';
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: Column(children: [
        Expanded(
          child: error != null
              ? const EmptyState(icon: Icons.cloud_off_outlined, text: 'تعذر تحميل الرسائل. تأكد من الإنترنت.')
              : msgs.isEmpty
                  ? EmptyState(
                      icon: Icons.forum_outlined,
                      text: widget.asTeacher ? 'لا رسائل بعد.' : 'اكتب سؤالك حول المقياس وسيرد عليك الأستاذ هنا.')
                  : ListView.builder(
                      controller: scroll,
                      reverse: true,
                      padding: const EdgeInsets.all(14),
                      itemCount: msgs.length,
                      itemBuilder: (c, i) {
                        final m = msgs[msgs.length - 1 - i];
                        final me = m.from == mine;
                        return Align(
                          alignment: me ? AlignmentDirectional.centerStart : AlignmentDirectional.centerEnd,
                          child: Container(
                            key: ValueKey('msg-${m.at}'),
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            constraints: BoxConstraints(maxWidth: MediaQuery.of(c).size.width * 0.78),
                            decoration: BoxDecoration(
                              color: me ? AppColors.primary.withValues(alpha: 0.14) : AppColors.surface,
                              border: Border.all(color: me ? AppColors.primary.withValues(alpha: 0.3) : AppColors.border),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(m.text, style: const TextStyle(fontSize: 15, height: 1.4)),
                              const SizedBox(height: 3),
                              Text(_hhmm(m.at), style: TextStyle(fontSize: 11, color: AppColors.muted)),
                            ]),
                          ),
                        );
                      },
                    ),
        ),
        SafeArea(
          top: false,
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
            decoration: BoxDecoration(
              color: AppColors.surface,
              border: Border(top: BorderSide(color: AppColors.border)),
              boxShadow: AppColors.cardShadow,
            ),
            child: Row(children: [
              Expanded(
                child: TextField(
                  key: const ValueKey('chat-input'),
                  controller: input,
                  minLines: 1,
                  maxLines: 4,
                  maxLength: kChatMaxLen,
                  buildCounter: (_, {required currentLength, required isFocused, maxLength}) => null,
                  decoration: const InputDecoration(hintText: 'اكتب رسالة...'),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                key: const ValueKey('chat-send'),
                onPressed: sending ? null : _send,
                icon: const Icon(Icons.send_rounded),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}

/// The teacher's inbox: every student who wrote about this module.
class TeacherInbox extends StatefulWidget {
  const TeacherInbox({super.key});
  @override
  State<TeacherInbox> createState() => _TeacherInboxState();
}

class _TeacherInboxState extends State<TeacherInbox> {
  List<ChatThread>? list;
  Map<String, int> seen = {};
  bool failed = false;

  String get _code => context.read<AppState>().course.portalCode;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final code = _code;
    if (code.isEmpty) {
      setState(() => list = const []);
      return;
    }
    try {
      final l = await chatSource.threads(code).timeout(const Duration(seconds: 20));
      final s = {for (final t in l) t.reg: await chatSeenAt(code, t.reg)};
      if (mounted) {
        setState(() {
          list = l;
          seen = s;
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

  String _nameOf(ChatThread t) {
    final app = context.read<AppState>();
    for (final s in app.snap.students) {
      if (s.regKey == t.reg || s.regNo.trim() == t.reg) return s.fullName;
    }
    return t.name.isEmpty ? t.reg : t.name;
  }

  @override
  Widget build(BuildContext context) {
    final code = context.watch<AppState>().course.portalCode;
    return Scaffold(
      appBar: AppBar(title: const Text('رسائل الطلبة')),
      body: list == null
          ? const Center(child: CircularProgressIndicator())
          : code.isEmpty
              ? const EmptyState(icon: Icons.forum_outlined, text: 'فعّل بوابة الطلبة من الإعدادات أولاً.')
              : RefreshIndicator(
                  onRefresh: _load,
                  child: list!.isEmpty
                      ? ListView(children: [
                          const SizedBox(height: 80),
                          EmptyState(
                              icon: failed ? Icons.cloud_off_outlined : Icons.forum_outlined,
                              text: failed ? 'تعذر تحميل الرسائل. اسحب للتحديث.' : 'لا رسائل من الطلبة بعد.'),
                        ])
                      : ListView.separated(
                          padding: const EdgeInsets.all(14),
                          itemCount: list!.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (c, i) {
                            final t = list![i];
                            final unread = chatUnread(t, seen[t.reg] ?? 0, asTeacher: true);
                            final name = _nameOf(t);
                            return Material(
                              color: AppColors.surface,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(20),
                                side: BorderSide(color: unread ? AppColors.primary : AppColors.border),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: ListTile(
                                key: ValueKey('thread-${t.reg}'),
                                leading: CircleAvatar(
                                  backgroundColor: AppColors.primary.withValues(alpha: 0.14),
                                  child: Icon(Icons.person_outline, color: AppColors.primary),
                                ),
                                title: Text(name, style: TextStyle(fontWeight: unread ? FontWeight.w800 : FontWeight.w600)),
                                subtitle: Text(t.lastText, maxLines: 1, overflow: TextOverflow.ellipsis),
                                trailing: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                                  Text(_hhmm(t.lastAt), style: TextStyle(fontSize: 11, color: AppColors.muted)),
                                  if (unread) ...[
                                    const SizedBox(height: 4),
                                    Icon(Icons.circle, size: 10, color: AppColors.primary),
                                  ],
                                ]),
                                onTap: () async {
                                  await pushApp(
                                      context,
                                      ChatScreen(code: code, reg: t.reg, title: name, studentName: t.name.isEmpty ? name : t.name, asTeacher: true));
                                  _load();
                                },
                              ),
                            );
                          },
                        ),
                ),
    );
  }
}
