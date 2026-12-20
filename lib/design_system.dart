import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'theme.dart' show darkMode;

/// The app's design system.
///
/// One place for the tokens (colour, radius, spacing, elevation, type, motion)
/// and for the components every screen is built from. It follows the direction
/// the teacher picked: a pale page, a white card with a generous radius and a
/// soft shadow, one deep-teal action with a soft offset shadow under it, pale
/// blue for quiet marks, and a dark bar at the bottom edge for feedback.
///
/// Nothing here reaches into state or Firebase: a screen passes words and
/// callbacks in, so the look can change without touching behaviour.
class Ds {
  static bool get _d => darkMode.value;

  /// The family token. Swapping the app font is this one line plus the asset.
  static const String fontFamily = 'Tajawal';

  // ---- colour -------------------------------------------------------------
  static Color get page => _d ? const Color(0xFF0B1620) : const Color(0xFFF1F3F6);
  static Color get card => _d ? const Color(0xFF13222E) : const Color(0xFFFFFFFF);
  static Color get teal => _d ? const Color(0xFF35AEDC) : const Color(0xFF0E6E96);
  static Color get tealDeep => _d ? const Color(0xFF7FD3F0) : const Color(0xFF0A5C7D);
  static Color get onTeal => _d ? const Color(0xFF04202B) : const Color(0xFFFFFFFF);
  static Color get pale => _d ? const Color(0xFF16303F) : const Color(0xFFDDEBF4);
  static Color get soft => _d ? const Color(0xFF1A2C3A) : const Color(0xFFF3F5F7);
  static Color get line => _d ? const Color(0xFF254053) : const Color(0xFFE3E8ED);
  static Color get ink => _d ? const Color(0xFFE8F0F5) : const Color(0xFF14202B);
  static Color get muted => _d ? const Color(0xFFA8BAC6) : const Color(0xFF6B7885);
  static Color get body => _d ? const Color(0xFFCBD9E2) : const Color(0xFF4E5C68);
  static Color get good => _d ? const Color(0xFF4ADE80) : const Color(0xFF15803D);
  static Color get warn => _d ? const Color(0xFFFBBF24) : const Color(0xFFB45309);
  static Color get bad => _d ? const Color(0xFFF87171) : const Color(0xFFB91C1C);
  static Color get bar => _d ? const Color(0xFF1F2C36) : const Color(0xFF2C3339);

  // ---- geometry -----------------------------------------------------------
  static const double s1 = 4;
  static const double s2 = 8;
  static const double s3 = 12;
  static const double s4 = 16;
  static const double s5 = 20;
  static const double s6 = 24;
  static const double pageMargin = 16;

  static const Radius rCard = Radius.circular(24);
  static const Radius rButton = Radius.circular(16);
  static const Radius rField = Radius.circular(14);
  static const Radius rPill = Radius.circular(999);

  static List<BoxShadow> get cardShadow => [
        BoxShadow(
          color: (_d ? const Color(0xFF000000) : const Color(0xFF0B2333)).withValues(alpha: _d ? 0.35 : 0.07),
          blurRadius: 22,
          offset: const Offset(0, 8),
        ),
      ];

  static List<BoxShadow> get actionShadow => [
        BoxShadow(color: teal.withValues(alpha: 0.35), blurRadius: 16, offset: const Offset(0, 6)),
      ];

  // ---- type ---------------------------------------------------------------
  static TextStyle get h1 => TextStyle(fontFamily: fontFamily, fontSize: 22, fontWeight: FontWeight.w800, color: ink, height: 1.3);
  static TextStyle get h2 => TextStyle(fontFamily: fontFamily, fontSize: 18, fontWeight: FontWeight.w800, color: ink, height: 1.3);
  static TextStyle get h3 => TextStyle(fontFamily: fontFamily, fontSize: 15.5, fontWeight: FontWeight.w800, color: ink, height: 1.35);
  static TextStyle get sub => TextStyle(fontFamily: fontFamily, fontSize: 12.5, fontWeight: FontWeight.w500, color: _d ? const Color(0xFFAEC0CC) : const Color(0xFF5F6D79), height: 1.5);
  static TextStyle get text => TextStyle(fontFamily: fontFamily, fontSize: 13.5, color: body, height: 1.6);
  static TextStyle get label => TextStyle(fontFamily: fontFamily, fontSize: 12, fontWeight: FontWeight.w800, color: teal);
  static TextStyle get stat => TextStyle(fontFamily: fontFamily, fontSize: 26, fontWeight: FontWeight.w800, color: ink, height: 1.1);

  // ---- motion -------------------------------------------------------------
  static const Duration fast = Duration(milliseconds: 140);
  static const Duration base = Duration(milliseconds: 220);
  static const Duration slow = Duration(milliseconds: 340);
  static const Curve ease = Curves.easeOutCubic;
}

/// A page: the pale ground, a flat bar on top, and content with a clear margin.
class DsPage extends StatelessWidget {
  final String? title;
  final Widget? action;
  final Widget child;
  final bool scroll;
  final EdgeInsets padding;
  final Widget? bottomBar;

  const DsPage({
    super.key,
    this.title,
    this.action,
    required this.child,
    this.scroll = true,
    this.padding = const EdgeInsets.fromLTRB(Ds.pageMargin, 6, Ds.pageMargin, 24),
    this.bottomBar,
  });

  @override
  Widget build(BuildContext context) {
    final body = scroll
        ? ListView(padding: padding, children: [child])
        : Padding(padding: padding, child: child);
    return Scaffold(
      backgroundColor: Ds.page,
      appBar: title == null
          ? null
          : AppBar(
              title: Text(title!, style: Ds.h2),
              backgroundColor: Ds.page,
              foregroundColor: Ds.ink,
              surfaceTintColor: Colors.transparent,
              elevation: 0,
              actions: action == null ? null : [action!, const SizedBox(width: 12)],
            ),
      body: body,
      bottomNavigationBar: bottomBar,
    );
  }
}

/// The white card: 24 radius, soft shadow, clear inner margin.
class DsCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  const DsCard({super.key, required this.child, this.padding = const EdgeInsets.fromLTRB(16, 16, 16, 18)});

  @override
  Widget build(BuildContext context) => Container(
        padding: padding,
        decoration: BoxDecoration(color: Ds.card, borderRadius: const BorderRadius.all(Ds.rCard), boxShadow: Ds.cardShadow),
        child: child,
      );
}

/// A card's head: a tinted icon tile, a bold title with a grey line under it,
/// and the pale count mark on the far side.
class DsHead extends StatelessWidget {
  final IconData icon;
  final Color? tint;
  final String title;
  final String? subtitle;
  final String? pill;
  final Widget? trailing;

  const DsHead({super.key, required this.icon, this.tint, required this.title, this.subtitle, this.pill, this.trailing});

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DsIconTile(icon, tint: tint),
          const SizedBox(width: Ds.s3),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: Ds.h2, textAlign: TextAlign.start),
              if (subtitle != null) ...[
                const SizedBox(height: 3),
                Text(subtitle!, style: Ds.sub, textAlign: TextAlign.start),
              ],
            ]),
          ),
          if (pill != null) ...[const SizedBox(width: 10), DsPill(pill!)],
          if (trailing != null) ...[const SizedBox(width: 10), trailing!],
        ],
      );
}

/// The pale count mark: «مختارة 2».
class DsPill extends StatelessWidget {
  final String text;
  final Color? color;
  const DsPill(this.text, {super.key, this.color});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(color: color ?? Ds.pale, borderRadius: const BorderRadius.all(Ds.rPill)),
        child: Text(text, style: TextStyle(fontFamily: Ds.fontFamily, fontSize: 12, fontWeight: FontWeight.w800, color: Ds.teal)),
      );
}

/// A tinted rounded icon tile.
class DsIconTile extends StatelessWidget {
  final IconData icon;
  final Color? tint;
  final double size;
  const DsIconTile(this.icon, {super.key, this.tint, this.size = 46});

  @override
  Widget build(BuildContext context) {
    final t = tint ?? Ds.teal;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: t.withValues(alpha: 0.13), borderRadius: BorderRadius.circular(14)),
      child: Icon(icon, size: size * 0.5, color: t),
    );
  }
}

/// The one action that matters: solid teal, bold, with the soft shadow beneath.
class DsPrimary extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool busy;
  final IconData? icon;
  final double height;
  const DsPrimary({super.key, required this.label, required this.onPressed, this.busy = false, this.icon, this.height = 52});

  @override
  Widget build(BuildContext context) => AnimatedContainer(
        duration: Ds.fast,
        decoration: BoxDecoration(
          borderRadius: const BorderRadius.all(Ds.rButton),
          boxShadow: onPressed == null ? null : Ds.actionShadow,
        ),
        child: FilledButton(
          onPressed: busy ? null : onPressed,
          style: FilledButton.styleFrom(
            backgroundColor: Ds.teal,
            foregroundColor: Ds.onTeal,
            disabledBackgroundColor: Ds.teal.withValues(alpha: 0.45),
            minimumSize: Size.fromHeight(height),
            shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Ds.rButton)),
            textStyle: const TextStyle(fontFamily: Ds.fontFamily, fontWeight: FontWeight.w800, fontSize: 16),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (busy) ...[
              SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2, color: Ds.onTeal),
              ),
              const SizedBox(width: 10),
            ] else if (icon != null) ...[
              Icon(icon, size: 20, color: Ds.onTeal),
              const SizedBox(width: 8),
            ],
            Flexible(
              child: Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontFamily: Ds.fontFamily, color: Ds.onTeal, fontWeight: FontWeight.w800, fontSize: 16)),
            ),
          ]),
        ),
      );
}

/// The quiet action next to the loud one.
class DsGhost extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  const DsGhost({super.key, required this.label, required this.onPressed, this.icon});

  @override
  Widget build(BuildContext context) => TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          minimumSize: const Size(84, 52),
          foregroundColor: Ds.muted,
          textStyle: const TextStyle(fontFamily: Ds.fontFamily, fontWeight: FontWeight.w700, fontSize: 15),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 18, color: Ds.muted), const SizedBox(width: 6)],
          Text(label, style: TextStyle(fontFamily: Ds.fontFamily, color: Ds.muted, fontWeight: FontWeight.w700, fontSize: 15)),
        ]),
      );
}

/// A large fully-rounded choice. Three states: chosen (solid teal with a white
/// check), free (white with a hairline), and held by someone else (white, a
/// lock, and a second grey line naming him).
class DsChoiceChip extends StatelessWidget {
  final String label;
  final bool selected;
  final String? note;
  final bool locked;
  final VoidCallback? onTap;
  final bool compact;
  const DsChoiceChip({
    super.key,
    required this.label,
    this.selected = false,
    this.note,
    this.locked = false,
    this.onTap,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final pad = EdgeInsets.symmetric(horizontal: compact ? 14 : 18, vertical: compact ? 9 : 12);
    if (locked) {
      return Container(
        padding: pad,
        decoration: BoxDecoration(color: Ds.card, borderRadius: const BorderRadius.all(Ds.rPill), border: Border.all(color: Ds.line)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.lock_outline, size: 14, color: Ds.muted),
          const SizedBox(width: 7),
          Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(label, style: TextStyle(fontFamily: Ds.fontFamily, fontSize: 13.5, fontWeight: FontWeight.w700, color: Ds.muted)),
            if (note != null) ...[
              const SizedBox(height: 1),
              Text(note!, style: TextStyle(fontFamily: Ds.fontFamily, fontSize: 10.5, color: Ds.muted, height: 1.3)),
            ],
          ]),
        ]),
      );
    }
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: Ds.fast,
        curve: Ds.ease,
        padding: pad,
        decoration: BoxDecoration(
          color: selected ? Ds.teal : Ds.card,
          borderRadius: const BorderRadius.all(Ds.rPill),
          border: Border.all(color: selected ? Ds.teal : Ds.line),
          boxShadow: selected ? [BoxShadow(color: Ds.teal.withValues(alpha: 0.28), blurRadius: 14, offset: const Offset(0, 5))] : null,
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (selected) ...[
            Container(
              width: 18,
              height: 18,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: Ds.onTeal, shape: BoxShape.circle),
              child: Icon(Icons.check, size: 12, color: Ds.teal),
            ),
            const SizedBox(width: 8),
          ],
          Text(
            label,
            style: TextStyle(
              fontFamily: Ds.fontFamily,
              fontSize: compact ? 13 : 14,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
              color: selected ? Ds.onTeal : Ds.ink,
            ),
          ),
        ]),
      ),
    );
  }
}

/// The pale row that explains instead of warning.
class DsInfoRow extends StatelessWidget {
  final String text;
  final IconData icon;
  const DsInfoRow(this.text, {super.key, this.icon = Icons.info_outline});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(color: Ds.soft, borderRadius: const BorderRadius.all(Ds.rField)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 18, color: Ds.muted),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: TextStyle(fontFamily: Ds.fontFamily, color: Ds.body, fontSize: 12.5, height: 1.5)),
          ),
        ]),
      );
}

/// A white field with a hairline, and the soft square submit beside it.
class DsAddRow extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final IconData leading;
  final IconData submitIcon;
  final VoidCallback onSubmit;
  const DsAddRow({
    super.key,
    required this.controller,
    required this.hint,
    required this.onSubmit,
    this.leading = Icons.add,
    this.submitIcon = Icons.arrow_forward,
  });

  @override
  Widget build(BuildContext context) => Row(children: [
        // The square submit sits on the right, the field's plus on its left.
        Material(
          color: Ds.pale,
          borderRadius: const BorderRadius.all(Ds.rField),
          child: InkWell(
            borderRadius: const BorderRadius.all(Ds.rField),
            onTap: onSubmit,
            child: SizedBox(width: 52, height: 50, child: Icon(submitIcon, size: 22, color: Ds.teal)),
          ),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Container(
            decoration: BoxDecoration(color: Ds.card, borderRadius: const BorderRadius.all(Ds.rField), border: Border.all(color: Ds.line)),
            child: TextField(
              controller: controller,
              textInputAction: TextInputAction.done,
              textAlign: TextAlign.right,
              style: TextStyle(fontFamily: Ds.fontFamily, fontSize: 14, color: Ds.ink),
              decoration: InputDecoration(
                isDense: true,
                filled: true,
                fillColor: Ds.card,
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                suffixIcon: Icon(leading, size: 20, color: Ds.muted),
                suffixIconConstraints: const BoxConstraints(minWidth: 38),
                hintText: hint,
                hintStyle: TextStyle(fontFamily: Ds.fontFamily, color: Ds.muted, fontSize: 13.5),
              ),
              onSubmitted: (_) => onSubmit(),
            ),
          ),
        ),
      ]);
}

/// A soft bar that breathes while something is loading.
class DsLoading extends StatefulWidget {
  final double height;
  final int lines;
  const DsLoading({super.key, this.height = 14, this.lines = 3});

  @override
  State<DsLoading> createState() => _DsLoadingState();
}

class _DsLoadingState extends State<DsLoading> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (c, _) {
          final a = 0.35 + 0.35 * _c.value;
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (var i = 0; i < widget.lines; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: FractionallySizedBox(
                  alignment: AlignmentDirectional.centerStart,
                  widthFactor: i == widget.lines - 1 ? 0.6 : 1,
                  child: Container(
                    height: widget.height,
                    decoration: BoxDecoration(color: Ds.line.withValues(alpha: a), borderRadius: BorderRadius.circular(999)),
                  ),
                ),
              ),
          ]);
        },
      );
}

/// Nothing here yet, said kindly, with the one thing to do next.
class DsEmpty extends StatelessWidget {
  final IconData icon;
  final String title;
  final String body;
  final String? actionLabel;
  final VoidCallback? onAction;
  const DsEmpty({super.key, required this.icon, required this.title, required this.body, this.actionLabel, this.onAction});

  @override
  Widget build(BuildContext context) => DsCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Align(alignment: AlignmentDirectional.centerStart, child: DsIconTile(icon, size: 52)),
          const SizedBox(height: 14),
          Text(title, style: Ds.h2),
          const SizedBox(height: 8),
          Text(body, style: Ds.text),
          if (actionLabel != null) ...[
            const SizedBox(height: 18),
            DsPrimary(label: actionLabel!, onPressed: onAction),
          ],
        ]),
      );
}

/// Something failed, with the retry beside it.
class DsError extends StatelessWidget {
  final String title;
  final String body;
  final VoidCallback? onRetry;
  const DsError({super.key, required this.title, required this.body, this.onRetry});

  @override
  Widget build(BuildContext context) => DsCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Align(alignment: AlignmentDirectional.centerStart, child: DsIconTile(Icons.cloud_off_outlined, tint: Ds.bad, size: 52)),
          const SizedBox(height: 14),
          Text(title, style: Ds.h2),
          const SizedBox(height: 8),
          Text(body, style: Ds.text),
          if (onRetry != null) ...[
            const SizedBox(height: 18),
            DsPrimary(label: 'أعد المحاولة', onPressed: onRetry, icon: Icons.refresh),
          ],
        ]),
      );
}

/// The rounded dialog of the same language. Returns true on the primary action.
class DsDialog {
  static Future<bool> show(
    BuildContext context, {
    required IconData icon,
    Color? tint,
    String? title,
    required String body,
    String confirm = 'موافق',
    String cancel = 'إلغاء',
    bool destructive = false,
  }) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => Dialog(
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Ds.rCard)),
        backgroundColor: Ds.card,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Align(alignment: AlignmentDirectional.centerStart, child: DsIconTile(icon, tint: destructive ? Ds.bad : (tint ?? Ds.teal), size: 48)),
            const SizedBox(height: 14),
            if (title != null) ...[
              Text(title, style: Ds.h2),
              const SizedBox(height: 8),
            ],
            Text(body, style: Ds.text),
            const SizedBox(height: 18),
            Row(children: [
              Expanded(
                child: destructive
                    ? FilledButton(
                        onPressed: () => Navigator.pop(c, true),
                        style: FilledButton.styleFrom(
                          backgroundColor: Ds.bad,
                          minimumSize: const Size.fromHeight(52),
                          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Ds.rButton)),
                        ),
                        child: Text(confirm, style: TextStyle(fontFamily: Ds.fontFamily, fontWeight: FontWeight.w800, fontSize: 16, color: Ds.card)),
                      )
                    : DsPrimary(label: confirm, onPressed: () => Navigator.pop(c, true)),
              ),
              const SizedBox(width: 10),
              DsGhost(label: cancel, onPressed: () => Navigator.pop(c, false)),
            ]),
          ]),
        ),
      ),
    );
    return ok ?? false;
  }
}

/// The dark bar at the bottom edge.
class DsSnack {
  static void show(BuildContext context, String msg, {bool error = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: error ? Ds.bad : Ds.bar,
          margin: const EdgeInsets.fromLTRB(14, 0, 14, 14),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Ds.rField)),
          content: Text(
            msg,
            style: TextStyle(fontFamily: Ds.fontFamily, color: error ? Colors.white : const Color(0xFFF3F6F8), fontSize: 13.5, height: 1.5),
          ),
        ),
      );
  }
}

/// A small helper for the soft chart/list ground some cards sit on.
class DsSheet extends StatelessWidget {
  final Widget child;
  const DsSheet({super.key, required this.child});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(color: Ds.soft, borderRadius: const BorderRadius.all(Ds.rField)),
        child: child,
      );
}

/// A tiny deterministic pseudo-random for the soft background glow, so a
/// repaint never moves it.
double dsJitter(int seed) => (math.sin(seed * 12.9898) * 43758.5453).abs() % 1;
