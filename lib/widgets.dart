import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'app_state.dart';

import 'models.dart';

import 'design_system.dart';
import 'theme.dart';

/// A thin line that says the screen is showing the copy kept on the phone,
/// and how old it is. It never guesses: without a copy it says nothing, and a
/// server snapshot removes it the moment one arrives.
class OfflineStrip extends StatelessWidget {
  const OfflineStrip({super.key});

  @override
  Widget build(BuildContext context) {
    AppState app;
    try {
      app = context.watch<AppState>();
    } catch (_) {
      return const SizedBox.shrink();
    }
    if (!app.fromCache) return const SizedBox.shrink();
    final at = app.cachedAt;
    final when = at == null
        ? ''
        : ' · آخر تحديث ${at.hour.toString().padLeft(2, '0')}:${at.minute.toString().padLeft(2, '0')}';
    return Container(
      width: double.infinity,
      color: AppColors.warn.withValues(alpha: 0.14),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      child: Row(children: [
        Icon(Icons.cloud_off_outlined, size: 16, color: AppColors.warn),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            'بلا اتصال — هذه آخر نسخة محفوظة$when',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.warn),
          ),
        ),
      ]),
    );
  }
}

class Panel extends StatelessWidget {
  final String? title;
  final Widget? trailing;
  final Widget child;
  final EdgeInsets padding;
  const Panel({
    super.key,
    this.title,
    this.trailing,
    required this.child,
    this.padding = const EdgeInsets.all(14),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(24),
        boxShadow: AppColors.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null)
            Padding(
              padding: EdgeInsets.fromLTRB(16, 14, trailing == null ? 16 : 8, 0),
              child: Row(children: [
                Expanded(
                  child: Text(title!,
                      style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800)),
                ),
                ?trailing,
              ]),
            ),
          Padding(
            padding: title == null
                ? const EdgeInsets.fromLTRB(16, 14, 16, 16)
                : EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: child,
          ),
        ],
      ),
    );
  }
}

class Kpi extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  const Kpi({super.key, required this.label, required this.value, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
      decoration: BoxDecoration(
        color: Ds.card,
        borderRadius: const BorderRadius.all(Ds.rCard),
        boxShadow: Ds.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(children: [
            Container(
              width: 30,
              height: 30,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: Ds.teal.withValues(alpha: 0.13), borderRadius: BorderRadius.circular(10)),
              child: Icon(icon, size: 17, color: Ds.teal),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontFamily: Ds.fontFamily, fontSize: 12, height: 1.35, color: Ds.muted)),
            ),
          ]),
          const SizedBox(height: 10),
          Text(value, style: Ds.stat),
        ],
      ),
    );
  }
}

class Skeleton extends StatelessWidget {
  final double height;
  final double? width;
  const Skeleton({super.key, this.height = 16, this.width});
  @override
  Widget build(BuildContext context) => Container(
        height: height,
        width: width,
        decoration: BoxDecoration(
          color: AppColors.border,
          borderRadius: BorderRadius.circular(6),
        ),
      );
}

class LoadingList extends StatelessWidget {
  const LoadingList({super.key});
  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.all(14),
        children: [
          for (var i = 0; i < 6; i++)
            const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: Skeleton(height: 56),
            ),
        ],
      );
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String text;
  final String? action;
  final VoidCallback? onAction;
  const EmptyState({super.key, required this.icon, required this.text, this.action, this.onAction});

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 44, color: AppColors.muted),
            const SizedBox(height: 12),
            Text(text,
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.muted, fontSize: 15)),
            if (action != null) ...[
              const SizedBox(height: 16),
              FilledButton(onPressed: onAction, child: Text(action!)),
            ],
          ]),
        ),
      );
}

/// In-app confirmation dialog. Never uses system alerts.
Future<bool> confirmDialog(BuildContext context, String message,
    {String ok = 'تأكيد', bool danger = false}) async {
  return DsDialog.show(
    context,
    icon: danger ? Icons.delete_outline : Icons.help_outline,
    body: message,
    confirm: ok,
    destructive: danger,
  );
}

void toast(BuildContext context, String msg) => DsSnack.show(context, msg);

Color statusColor(String label) => switch (label) {
      'ناجح' || 'حاضر' => AppColors.good,
      'استدراك' || 'غائب' || 'منقطع' => AppColors.bad,
      'متأخر' || 'مبرر' => AppColors.warn,
      _ => AppColors.muted,
    };

Color statusColorOf(ResStatus s) => switch (s) {
      ResStatus.notStarted => AppColors.muted,
      ResStatus.inProgress => AppColors.primary,
      ResStatus.submitted => AppColors.warn,
      ResStatus.graded => AppColors.good,
    };


/// Opens [page] on top of the current screen and keeps the teacher's
/// [AppState] available to it. Pushed routes live under the Navigator, which
/// sits above the provider, so they need it passed in explicitly.
Future<T?> pushApp<T>(BuildContext context, Widget page) {
  final app = context.read<AppState>();
  return Navigator.push<T>(
    context,
    MaterialPageRoute(builder: (_) => ChangeNotifierProvider<AppState>.value(value: app, child: page)),
  );
}


/// Hardware back on a root screen: first [onBack] (return false when there is
/// nothing to go back to), then "press again to exit" within two seconds.
class ExitGuard extends StatefulWidget {
  final Widget child;
  final bool Function()? onBack;
  final VoidCallback? onExit; // replaced in tests
  const ExitGuard({super.key, required this.child, this.onBack, this.onExit});
  @override
  State<ExitGuard> createState() => _ExitGuardState();
}

class _ExitGuardState extends State<ExitGuard> {
  DateTime? _last;

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (widget.onBack?.call() ?? false) return;
        final now = DateTime.now();
        if (_last != null && now.difference(_last!) < const Duration(seconds: 2)) {
          (widget.onExit ?? SystemNavigator.pop)();
          return;
        }
        _last = now;
        toast(context, 'اضغط مرة أخرى للخروج');
      },
      child: widget.child,
    );
  }
}

/// A field that offers the values the platform already knows and still lets a
/// new one be typed. The teacher's module form and the student's sign-up read
/// the same list, so both sides say the same words.
class PickOrType extends StatefulWidget {
  final TextEditingController controller;
  final String label;
  final List<String> options;
  final String hint;
  final int max;
  /// When true the value can only come from [options]: no free typing, so a
  /// field that must name one of the university's specialties can never be
  /// saved with a faculty name typed by hand.
  final bool strict;
  const PickOrType({
    super.key,
    required this.controller,
    required this.label,
    this.options = const [],
    this.hint = '',
    this.max = 80,
    this.strict = false,
  });

  @override
  State<PickOrType> createState() => _PickOrTypeState();
}

class _PickOrTypeState extends State<PickOrType> {
  static const _manual = 'إدخال يدوي…';
  bool manual = false;

  @override
  Widget build(BuildContext context) {
    final typed = widget.controller.text.trim();
    final match = typed.isEmpty ? '' : Student.matchKey(typed);
    final picked = widget.options.where((o) => Student.matchKey(o) == match).toList();
    final known = typed.isEmpty || picked.isNotEmpty;
    if (!widget.strict && (manual || widget.options.isEmpty || !known)) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: widget.controller,
          maxLength: widget.max,
          decoration: InputDecoration(
            labelText: widget.label,
            hintText: widget.hint,
            counterText: '',
            suffixIcon: widget.options.isEmpty
                ? null
                : IconButton(
                    tooltip: 'اختر من القائمة',
                    icon: const Icon(Icons.list),
                    onPressed: () => setState(() {
                      manual = false;
                      widget.controller.clear();
                    }),
                  ),
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: DropdownButtonFormField<String>(
        initialValue: picked.isEmpty ? null : picked.first,
        decoration: InputDecoration(labelText: widget.label, hintText: widget.hint),
        items: [
          for (final o in widget.options) DropdownMenuItem(value: o, child: Text(o)),
          if (!widget.strict) const DropdownMenuItem(value: _manual, child: Text(_manual)),
        ],
        onChanged: (v) {
          if (v == _manual) {
            setState(() {
              manual = true;
              widget.controller.clear();
            });
            return;
          }
          widget.controller.text = v ?? '';
        },
      ),
    );
  }
}

/// One entry in a side drawer: a tinted icon tile, the label, an optional
/// second line, and a filled pill when it is where the reader already is.
/// The same tile is used by the teacher's drawer and the student's, so the
/// two sides cannot drift apart.
class DrawerTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? hint;
  final bool selected;
  final Color? tone;
  final bool divider;
  final VoidCallback onTap;
  const DrawerTile({
    super.key,
    required this.icon,
    required this.label,
    this.hint,
    this.selected = false,
    this.tone,
    this.divider = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tint = tone ?? (selected ? AppColors.primary : AppColors.muted);
    final labelColor = tone ?? (selected ? AppColors.primary : AppColors.text);
    return Column(children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Material(
          color: selected ? AppColors.primary.withValues(alpha: 0.10) : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
              child: Row(children: [
                Icon(icon, size: 20, color: tint),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text(label,
                        style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: selected ? FontWeight.w800 : FontWeight.w700,
                            color: labelColor)),
                    if (hint != null) ...[
                      const SizedBox(height: 2),
                      Text(hint!, maxLines: 2, style: TextStyle(fontSize: 11.5, color: AppColors.muted)),
                    ],
                  ]),
                ),
              ]),
            ),
          ),
        ),
      ),
      if (divider)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Container(height: 1, color: Ds.line),
        ),
    ]);
  }
}

/// A quiet heading inside a drawer: «المقياس», «الحساب».
class DrawerSection extends StatelessWidget {
  final String label;
  const DrawerSection(this.label, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 14, 24, 6),
        child: Text(label,
            style: TextStyle(
                fontSize: 11.5, fontWeight: FontWeight.w700, color: AppColors.muted, letterSpacing: 0.3)),
      );
}

/// The reference components now live in the design system; these names stay so
/// older call sites keep working and cannot drift from it.
class RefCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  const RefCard({super.key, required this.child, this.padding = const EdgeInsets.fromLTRB(16, 16, 16, 18)});
  @override
  Widget build(BuildContext context) => DsCard(padding: padding, child: child);
}

class RefPill extends StatelessWidget {
  final String text;
  const RefPill(this.text, {super.key});
  @override
  Widget build(BuildContext context) => DsPill(text);
}

class RefIconTile extends StatelessWidget {
  final IconData icon;
  final Color tint;
  final double size;
  const RefIconTile(this.icon, {super.key, this.tint = kRefTeal, this.size = 46});
  @override
  Widget build(BuildContext context) => DsIconTile(icon, tint: tint, size: size);
}

class RefPrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool busy;
  const RefPrimaryButton({super.key, required this.label, required this.onPressed, this.busy = false});
  @override
  Widget build(BuildContext context) => DsPrimary(label: label, onPressed: onPressed, busy: busy);
}
