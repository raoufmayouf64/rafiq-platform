import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuthException;
import 'package:material_ui/material_ui.dart';

import '../admin_store.dart';
import '../auth_service.dart';
import '../update_check.dart';
import '../widgets.dart';
import 'admin_ui.dart';

/// The manager's own account: his password, the other managers, the version.
class AdminAccount extends StatefulWidget {
  final AdminStore store;
  final AuthService service;
  final Account account;
  const AdminAccount({super.key, required this.store, required this.service, required this.account});

  @override
  State<AdminAccount> createState() => _AdminAccountState();
}

class _AdminAccountState extends State<AdminAccount> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _again = TextEditingController();
  List<AccountRow> accounts = const [];
  bool busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _again.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final a = await widget.store.accounts();
      if (!mounted) return;
      setState(() => accounts = a);
    } catch (_) {
      // The list stays empty; the rest of the screen still works.
    }
  }

  Future<void> _changePassword() async {
    final cur = _current.text, next = _next.text, again = _again.text;
    if (cur.isEmpty) return toast(context, 'اكتب كلمة السر الحالية.');
    if (next.length < 6) return toast(context, 'كلمة السر الجديدة 6 أحرف على الأقل.');
    if (next != again) return toast(context, 'كلمتا السر الجديدتان غير متطابقتين.');
    setState(() => busy = true);
    try {
      await widget.service.changePassword(current: cur, next: next);
      _current.clear();
      _next.clear();
      _again.clear();
      if (mounted) toast(context, 'تم تغيير كلمة السر.');
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      final msg = switch (e.code) {
        'wrong-password' || 'invalid-credential' => 'كلمة السر الحالية غير صحيحة.',
        'weak-password' => 'كلمة السر الجديدة ضعيفة. اختر واحدة أقوى.',
        'too-many-requests' => 'محاولات كثيرة. أعد المحاولة بعد قليل.',
        'requires-recent-login' => 'سجّل الخروج ثم الدخول، وأعد المحاولة.',
        _ => 'تعذر تغيير كلمة السر.',
      };
      toast(context, msg);
    } catch (_) {
      if (mounted) toast(context, 'تعذر تغيير كلمة السر. تحقق من الاتصال.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _promoteSheet() async {
    final candidates = [
      for (final r in accounts)
        if (r.isTeacher && r.approved && !r.suspended) r
    ];
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('ترقية أستاذ إلى مدير', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            const Text(
              'يصبح قادرا على قبول الأساتذة، حجب الحسابات وكتابة الإعلانات. لا رجوع عن هذا من التطبيق.',
              style: TextStyle(fontSize: 12.5, color: AdminColors.muted, height: 1.5),
            ),
            const SizedBox(height: 14),
            if (candidates.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Text('لا يوجد أستاذ مقبول يمكن ترقيته.', style: TextStyle(fontSize: 13, color: AdminColors.muted)),
              )
            else
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final r in candidates)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: AdminCard(
                          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                          child: Row(children: [
                            AdminAvatar(initial: r.name, size: 38),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(r.name.isEmpty ? r.uid : r.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                                if (r.email.isNotEmpty)
                                  Text(r.email,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      textDirection: TextDirection.ltr,
                                      style: const TextStyle(fontSize: 11.5, color: AdminColors.muted)),
                              ]),
                            ),
                            const SizedBox(width: 8),
                            SizedBox(
                              width: 96,
                              child: AdminOutlineButton(
                                label: 'ترقية',
                                height: 38,
                                onPressed: () async {
                                  if (!await confirmDialog(c, 'ترقية ${r.name} إلى مدير؟', ok: 'ترقية', danger: true)) return;
                                  try {
                                    await widget.store.promoteAdmin(r.uid);
                                    if (c.mounted) Navigator.of(c).pop();
                                    await _load();
                                    if (mounted) toast(context, 'تمت الترقية');
                                  } catch (_) {
                                    if (c.mounted) toast(c, 'تعذرت الترقية. تحقق من الاتصال.');
                                  }
                                },
                              ),
                            ),
                          ]),
                        ),
                      ),
                  ],
                ),
              ),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final managers = [for (final r in accounts) if (r.role == 'admin') r];
    return Scaffold(
      backgroundColor: AdminColors.bg,
      body: Stack(children: [
        AdminHeader(
          title: 'حسابي',
          subtitle: 'مدير المنصة',
          initial: widget.account.first,
        ),
        Positioned(
          top: 40,
          left: 10,
          child: IconButton(
            icon: const Icon(Icons.close, color: Colors.white),
            tooltip: 'رجوع',
            onPressed: () => Navigator.of(context).maybePop(),
          ),
        ),
        ListView(
          padding: EdgeInsets.zero,
          children: [
            const SizedBox(height: 152),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                AdminCard(
                  child: Row(children: [
                    AdminAvatar(initial: widget.account.first, size: 48),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(widget.account.name.isEmpty ? 'مدير' : widget.account.name,
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AdminColors.text)),
                        const SizedBox(height: 3),
                        Text(widget.account.role == 'admin' ? 'مدير المنصة' : widget.account.role,
                            style: const TextStyle(fontSize: 12.5, color: AdminColors.muted)),
                      ]),
                    ),
                    AdminChip.active('مدير'),
                  ]),
                ),
                const SizedBox(height: 22),
                const AdminSection(title: 'تغيير كلمة السر'),
                AdminCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    _PwField(controller: _current, hint: 'كلمة السر الحالية'),
                    const SizedBox(height: 10),
                    _PwField(controller: _next, hint: 'كلمة السر الجديدة'),
                    const SizedBox(height: 10),
                    _PwField(controller: _again, hint: 'تأكيد كلمة السر الجديدة'),
                    const SizedBox(height: 14),
                    AdminPrimaryButton(
                      label: 'حفظ كلمة السر',
                      icon: Icons.lock_outline,
                      onPressed: busy ? null : _changePassword,
                    ),
                  ]),
                ),
                const SizedBox(height: 22),
                AdminSection(title: 'مديرو المنصة', badge: managers.isEmpty ? null : '${managers.length}'),
                AdminCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    for (final r in managers)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Row(children: [
                          AdminAvatar(initial: r.name, size: 34),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(r.name.isEmpty ? r.uid : r.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: AdminColors.text)),
                          ),
                          if (r.uid == widget.store.uid)
                            AdminChip(label: 'أنت', bg: AdminColors.tealBg, fg: AdminColors.primary),
                        ]),
                      ),
                    if (managers.isEmpty)
                      const Text('لا توجد قائمة مديرين محمّلة.', style: TextStyle(fontSize: 12.5, color: AdminColors.muted)),
                    const SizedBox(height: 6),
                    AdminOutlineButton(label: 'ترقية أستاذ إلى مدير', icon: Icons.person_add_alt, onPressed: _promoteSheet),
                  ]),
                ),
                const SizedBox(height: 22),
                const AdminSection(title: 'التطبيق'),
                AdminCard(
                  child: Column(children: [
                    _kv('تطبيق الإدارة', 'الإصدار $kVersionName (بناء $kBuildNumber)'),
                    _kv('منصة الرفيق', 'rafiq-platform'),
                  ]),
                ),
                const SizedBox(height: 22),
                AdminQuietButton(
                  label: 'تسجيل الخروج',
                  icon: Icons.logout,
                  onPressed: () async {
                    if (!await confirmDialog(context, 'تسجيل الخروج من تطبيق الإدارة؟', ok: 'خروج')) return;
                    await widget.service.signOut();
                  },
                ),
                const SizedBox(height: 26),
              ]),
            ),
          ],
        ),
      ]),
    );
  }
}

class _PwField extends StatefulWidget {
  final TextEditingController controller;
  final String hint;
  const _PwField({required this.controller, required this.hint});

  @override
  State<_PwField> createState() => _PwFieldState();
}

class _PwFieldState extends State<_PwField> {
  bool hidden = true;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(color: AdminColors.field, borderRadius: BorderRadius.circular(16), border: Border.all(color: AdminColors.line)),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(children: [
        Expanded(
          child: TextField(
            controller: widget.controller,
            obscureText: hidden,
            style: const TextStyle(fontSize: 13.5, color: AdminColors.text),
            decoration: InputDecoration(
              hintText: widget.hint,
              hintStyle: const TextStyle(color: Color(0xFF94A3B8), fontSize: 13.5),
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              isDense: true,
              filled: false,
              contentPadding: const EdgeInsets.symmetric(vertical: 14),
            ),
          ),
        ),
        GestureDetector(
          onTap: () => setState(() => hidden = !hidden),
          child: Icon(hidden ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 18, color: AdminColors.muted),
        ),
      ]),
    );
  }
}

Widget _kv(String k, String v) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(children: [
        Text(k, style: const TextStyle(fontSize: 13, color: AdminColors.muted)),
        const Spacer(),
        Text(v, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AdminColors.text)),
      ]),
    );
