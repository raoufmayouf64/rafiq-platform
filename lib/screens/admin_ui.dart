import 'package:material_ui/material_ui.dart';

import '../admin_store.dart';
import '../theme.dart';
import '../widgets.dart';

/// The admin area's palette, taken from the approved mockups. The brand
/// colours stay put; the page, the cards and the ink follow the device theme
/// like the rest of the app, so dark mode is not half applied.
class AdminColors {
  static bool get _d => darkMode.value;
  static const deep = Color(0xFF0A3F52);
  static const deep2 = Color(0xFF12879E);
  static const primary = Color(0xFF0D7D94);
  /// A teal that stays legible on a dark page: the brand primary is too deep
  /// to read as text once the surface turns dark.
  static Color get accentInk => _d ? const Color(0xFF4FB6CC) : primary;
  static Color get bg => _d ? const Color(0xFF0B1620) : const Color(0xFFF5F8FA);
  static Color get surface => _d ? const Color(0xFF13222E) : const Color(0xFFFFFFFF);
  static Color get text => _d ? const Color(0xFFE8F0F5) : const Color(0xFF0F172A);
  static Color get muted => _d ? const Color(0xFF9DB0BF) : const Color(0xFF64748B);
  static Color get line => _d ? const Color(0xFF254053) : const Color(0xFFE6EDF3);
  static Color get field => _d ? const Color(0xFF16232B) : const Color(0xFFF6F9FB);
  static Color get green => _d ? const Color(0xFF4ADE80) : const Color(0xFF15803D);
  static Color get greenBg => _d ? const Color(0xFF14301F) : const Color(0xFFE9F7EC);
  static Color get orange => _d ? const Color(0xFFFBBF24) : const Color(0xFFB45309);
  static Color get orangeBg => _d ? const Color(0xFF322415) : const Color(0xFFFDF0E3);
  static Color get red => _d ? const Color(0xFFF87171) : const Color(0xFFB91C1C);
  static Color get redBg => _d ? const Color(0xFF33191B) : const Color(0xFFFDECEC);
  static Color get blue => _d ? const Color(0xFF8AA4F8) : const Color(0xFF3B5BDB);
  static Color get blueBg => _d ? const Color(0xFF1B2340) : const Color(0xFFE8EEFB);
  static Color get tealBg => _d ? const Color(0xFF13313A) : const Color(0xFFE0F2F4);
  static Color get indigo => _d ? const Color(0xFF9BA3F0) : const Color(0xFF4C51BF);
  static Color get lavender => _d ? const Color(0xFF1E2140) : const Color(0xFFEEF0FB);
  static const shadow = Color(0x140A3F52);
  static const gradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [deep, deep2],
  );
}

/// The teal header every admin screen starts with.
class AdminHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  final String initial;
  final Widget? bottom;
  final double height;
  final VoidCallback? onAvatarTap;
  const AdminHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.initial = '',
    this.bottom,
    this.height = 168,
    this.onAvatarTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: AdminColors.gradient,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(34)),
      ),
      child: Stack(children: [
        // Two soft circles, the way the mockup shades the corner.
        Positioned(
          top: -70,
          right: -50,
          child: Container(width: 190, height: 190, decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0x14FFFFFF))),
        ),
        Positioned(
          bottom: -40,
          left: 60,
          child: Container(width: 120, height: 120, decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0x0DFFFFFF))),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 34, 20, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: const TextStyle(color: Colors.white, fontSize: 25, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  Text(subtitle, style: const TextStyle(color: Color(0xCCFFFFFF), fontSize: 13)),
                ]),
              ),
              const SizedBox(width: 12),
              GestureDetector(
                onTap: onAvatarTap,
                child: AdminAvatar(initial: initial, size: 52, onDark: true),
              ),
            ]),
            if (bottom != null) ...[const SizedBox(height: 14), bottom!],
          ]),
        ),
      ]),
    );
  }
}

/// The round initial badge used in the header and on every row.
class AdminAvatar extends StatelessWidget {
  final String initial;
  final double size;
  final bool onDark;
  final Color? bg;
  final Color? fg;
  const AdminAvatar({super.key, required this.initial, this.size = 44, this.onDark = false, this.bg, this.fg});

  @override
  Widget build(BuildContext context) {
    final letter = initial.trim().isEmpty ? 'م' : initial.trim().characters.first;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: bg ?? (onDark ? const Color(0x26FFFFFF) : AdminColors.tealBg),
        border: onDark ? Border.all(color: const Color(0x80FFFFFF), width: 1.4) : null,
      ),
      child: Text(
        letter,
        style: TextStyle(
          color: fg ?? (onDark ? Colors.white : AdminColors.primary),
          fontSize: size * 0.42,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

/// A white rounded card with the soft shadow the mockups use.
class AdminCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final EdgeInsets margin;
  final double radius;
  const AdminCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.margin = EdgeInsets.zero,
    this.radius = 20,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        color: AdminColors.surface,
        borderRadius: BorderRadius.circular(radius),
        boxShadow: const [BoxShadow(color: AdminColors.shadow, blurRadius: 18, offset: Offset(0, 6))],
      ),
      child: child,
    );
  }
}

/// A section heading, with an optional count badge on the far side.
class AdminSection extends StatelessWidget {
  final String title;
  final String? badge;
  final Widget? trailing;
  const AdminSection({super.key, required this.title, this.badge, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(children: [
        Expanded(
         child: Text(title, style:  TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AdminColors.text)),
        ),
        ?trailing,
        if (badge != null)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
            decoration: BoxDecoration(color: AdminColors.primary, borderRadius: BorderRadius.circular(20)),
            child: Text(badge!, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
          ),
      ]),
    );
  }
}

/// Small coloured tag: جديد / بانتظار / نشط / موقوف.
class AdminChip extends StatelessWidget {
  final String label;
  final Color bg;
  final Color fg;
  const AdminChip({super.key, required this.label, required this.bg, required this.fg});

  static AdminChip pending([String label = 'بانتظار']) =>
      AdminChip(label: label, bg: AdminColors.orangeBg, fg: AdminColors.orange);
  static AdminChip active([String label = 'نشط']) => AdminChip(label: label, bg: AdminColors.greenBg, fg: AdminColors.green);
  static AdminChip stopped([String label = 'موقوف']) => AdminChip(label: label, bg: AdminColors.redBg, fg: AdminColors.red);
  static AdminChip fresh([String label = 'جديد']) => AdminChip(label: label, bg: AdminColors.orangeBg, fg: AdminColors.orange);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
      child: Text(label, style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w700)),
    );
  }
}

/// The white search pill every admin list starts with.
class AdminSearchField extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  const AdminSearchField({super.key, required this.controller, required this.hint});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 50,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: AdminColors.surface,
        borderRadius: BorderRadius.circular(18),
        boxShadow: const [BoxShadow(color: AdminColors.shadow, blurRadius: 18, offset: Offset(0, 6))],
      ),
      child: Row(children: [
        const Icon(Icons.search, color: Color(0xFF94A3B8), size: 20),
        const SizedBox(width: 8),
        Expanded(
          child: TextField(
            controller: controller,
           style:  TextStyle(fontSize: 13.5, color: AdminColors.text),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: const TextStyle(color: Color(0xFF94A3B8), fontSize: 13.5),
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              isDense: true,
              filled: false,
              contentPadding: EdgeInsets.zero,
            ),
          ),
        ),
      ]),
    );
  }
}

/// The pill tabs (الكل / بانتظار / نشط) and (التخصصات / السنوات / الأفواج).
class AdminTabs extends StatelessWidget {
  final List<String> labels;
  final int index;
  final ValueChanged<int> onTap;
  const AdminTabs({super.key, required this.labels, required this.index, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Row(children: [
      for (var i = 0; i < labels.length; i++) ...[
        if (i > 0) const SizedBox(width: 10),
        Expanded(
          child: GestureDetector(
            onTap: () => onTap(i),
            child: Container(
              height: 46,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: i == index ? AdminColors.primary : AdminColors.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: i == index ? AdminColors.primary : AdminColors.line),
                boxShadow: i == index ? const [BoxShadow(color: AdminColors.shadow, blurRadius: 14, offset: Offset(0, 5))] : null,
              ),
              child: Text(
                labels[i],
                style: TextStyle(
                  color: i == index ? Colors.white : AdminColors.text,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      ],
    ]);
  }
}

/// Teal filled action.
class AdminPrimaryButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final double height;
  const AdminPrimaryButton({super.key, required this.label, this.icon, this.onPressed, this.height = 46});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: AdminColors.primary,
          disabledBackgroundColor: AdminColors.primary.withValues(alpha: 0.4),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          if (icon != null) ...[Icon(icon, size: 18), const SizedBox(width: 6)],
          Text(label, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
        ]),
      ),
    );
  }
}

/// Quiet grey action (رفض / إيقاف / إلغاء).
class AdminQuietButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final double height;
  const AdminQuietButton({super.key, required this.label, this.icon, this.onPressed, this.height = 46});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          backgroundColor: AdminColors.field,
          foregroundColor: const Color(0xFF475569),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          if (icon != null) ...[Icon(icon, size: 18), const SizedBox(width: 6)],
          Text(label, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
        ]),
      ),
    );
  }
}

/// Outlined white action (عرض الملف / إرجاع الحساب).
class AdminOutlineButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final double height;
  const AdminOutlineButton({super.key, required this.label, this.icon, this.onPressed, this.height = 46});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: AdminColors.accentInk,
          backgroundColor: AdminColors.surface,
         side:  BorderSide(color: AdminColors.line),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          if (icon != null) ...[Icon(icon, size: 18), const SizedBox(width: 6)],
          Text(label, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
        ]),
      ),
    );
  }
}

/// The tinted square tile that sits inside the stat cards.
class AdminIconTile extends StatelessWidget {
  final IconData icon;
  final Color bg;
  final Color fg;
  final double size;
  const AdminIconTile({super.key, required this.icon, required this.bg, required this.fg, this.size = 44});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(size * 0.32)),
      child: Icon(icon, size: size * 0.5, color: fg),
    );
  }
}

/// One line of the catalog (a specialty, a year or a group).
class AdminCatalogRow extends StatelessWidget {
  final String title;
  final String subtitle;
  final String initial;
  final bool warn;
  final VoidCallback? onTap;
  const AdminCatalogRow({
    super.key,
    required this.title,
    required this.subtitle,
    this.initial = '',
    this.warn = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(children: [
          warn
              ? Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: AdminColors.orangeBg, borderRadius: BorderRadius.circular(14)),
                 child:  Text('!', style: TextStyle(color: AdminColors.orange, fontSize: 18, fontWeight: FontWeight.w800)),
                )
              : AdminAvatar(initial: initial),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
             Text(title, style:  TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AdminColors.text)),
              const SizedBox(height: 3),
             Text(subtitle, style:  TextStyle(fontSize: 12.5, color: AdminColors.muted)),
            ]),
          ),
          const Icon(Icons.chevron_left, color: Color(0xFF94A3B8), size: 22),
        ]),
      ),
    );
  }
}

/// A labelled field for the composer.
class AdminField extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final int lines;
  final int? maxLength;
  const AdminField({super.key, required this.controller, required this.hint, this.lines = 1, this.maxLength});

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      maxLines: lines,
      maxLength: maxLength,
      textInputAction: lines > 1 ? TextInputAction.newline : TextInputAction.next,
     style:  TextStyle(fontSize: 14, color: AdminColors.text),
      decoration: InputDecoration(
        hintText: hint,
        counterText: '',
        hintStyle: const TextStyle(color: Color(0xFF94A3B8), fontSize: 13.5),
        filled: true,
        fillColor: AdminColors.field,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AdminColors.primary, width: 1.2),
        ),
      ),
    );
  }
}

/// Title + text + publish, the way the mockup shows the platform announcement.
class NoticeComposer extends StatefulWidget {
  final AdminStore store;
  final VoidCallback? onDone;
  const NoticeComposer({super.key, required this.store, this.onDone});

  @override
  State<NoticeComposer> createState() => _NoticeComposerState();
}

class _NoticeComposerState extends State<NoticeComposer> {
  final _title = TextEditingController();
  final _text = TextEditingController();
  bool busy = false;

  @override
  void initState() {
    super.initState();
    _text.addListener(() => setState(() {}));
  }

  Future<void> _publish() async {
    final text = _text.text.trim();
    if (text.isEmpty) return;
    setState(() => busy = true);
    try {
      await widget.store.sendTitledNotice(_title.text.trim(), text);
      _title.clear();
      _text.clear();
      widget.onDone?.call();
    } catch (_) {
      if (mounted) toast(context, 'تعذر النشر. تحقق من الاتصال ثم أعد المحاولة.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AdminField(controller: _title, hint: 'العنوان: صيانة يوم الجمعة', maxLength: 80),
      const SizedBox(height: 10),
      AdminField(controller: _text, hint: 'النص: المنصة متوقفة من 8 حتى 10 صباحا.', lines: 3, maxLength: 500),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(
          child: AdminPrimaryButton(
            label: busy ? '...' : 'نشر الإعلان',
            onPressed: busy || _text.text.trim().isEmpty ? null : _publish,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: AdminQuietButton(
            label: 'إلغاء',
            onPressed: busy
                ? null
                : () {
                    _title.clear();
                    _text.clear();
                  },
          ),
        ),
      ]),
    ]);
  }
}

/// Opens the composer in a sheet, from the home screen's "إعلان جديد".
Future<void> showNoticeComposer(BuildContext context, AdminStore store, {VoidCallback? onDone}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AdminColors.surface,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (c) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(c).viewInsets.bottom),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('إعلان لكل المنصة', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            NoticeComposer(store: store, onDone: () { Navigator.of(c).pop(); onDone?.call(); }),
          ]),
        ),
      ),
    ),
  );
}

/// Asks for one value (a specialty, a year, a group).
Future<String?> askValue(BuildContext context, String title, {String initial = ''}) {
  final c = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: AdminColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
      content: AdminField(controller: c, hint: 'اكتب القيمة'),
      actions: [
        TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('إلغاء')),
        FilledButton(
          onPressed: () {
            final v = c.text.trim();
            Navigator.of(ctx).pop(v.isEmpty ? null : v);
          },
          child: const Text('حفظ'),
        ),
      ],
    ),
  );
}

String dayLabel(DateTime? d) {
  if (d == null) return '';
  final now = DateTime.now();
  final same = now.year == d.year && now.month == d.month && now.day == d.day;
  if (same) return 'منشور اليوم';
  return 'منشور ${d.year}/${d.month}/${d.day}';
}
