import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Dark mode switch (settings). Saved on the device, applied app-wide.
final ValueNotifier<bool> darkMode = ValueNotifier(false);
const _darkKey = 'dark_mode_v1';

Future<void> loadDarkMode() async {
  try {
    darkMode.value = (await SharedPreferences.getInstance()).getBool(_darkKey) ?? false;
  } catch (_) {}
}

Future<void> setDarkMode(bool v) async {
  darkMode.value = v;
  try {
    await (await SharedPreferences.getInstance()).setBool(_darkKey, v);
  } catch (_) {}
}

/// Rebuilds every mounted widget, including const subtrees, so colours read
/// from [AppColors] are picked up after the theme changes.
void rebuildAll() {
  void visit(Element e) {
    e.markNeedsBuild();
    e.visitChildren(visit);
  }

  WidgetsBinding.instance.rootElement?.visitChildren(visit);
}

class AppColors {
  static bool get _d => darkMode.value;

  // The reference palette: a pale grey page, white cards, deep teal for what is
  // chosen and for the one action that matters, pale blue for quiet marks.
  static Color get bg => _d ? const Color(0xFF0B1620) : const Color(0xFFF1F3F6);
  static Color get surface => _d ? const Color(0xFF13222E) : const Color(0xFFFFFFFF);
  static Color get soft => _d ? const Color(0xFF1A2C3A) : const Color(0xFFF3F5F7);
  static Color get border => _d ? const Color(0xFF254053) : const Color(0xFFE3E8ED);
  static Color get primary => _d ? const Color(0xFF35AEDC) : const Color(0xFF0E6E96);
  static Color get text => _d ? const Color(0xFFE8F0F5) : const Color(0xFF14202B);
  static Color get muted => _d ? const Color(0xFF9DB0BF) : const Color(0xFF7A8794);
  static Color get good => _d ? const Color(0xFF4ADE80) : const Color(0xFF15803D);
  static Color get warn => _d ? const Color(0xFFFBBF24) : const Color(0xFFB45309);
  static Color get bad => _d ? const Color(0xFFF87171) : const Color(0xFFB91C1C);

  /// The soft shadow under a card, and the offset one under the primary action.
  static List<BoxShadow> get cardShadow => [
        BoxShadow(
          color: (_d ? const Color(0xFF000000) : const Color(0xFF0B2333)).withValues(alpha: _d ? 0.35 : 0.07),
          blurRadius: 22,
          offset: const Offset(0, 8),
        ),
      ];
  static List<BoxShadow> get actionShadow => [
        BoxShadow(color: primary.withValues(alpha: 0.35), blurRadius: 16, offset: const Offset(0, 6)),
      ];
}

const _tabular = [FontFeature.tabularFigures()];

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.primary,
    brightness: darkMode.value ? Brightness.dark : Brightness.light,
    primary: AppColors.primary,
    surface: AppColors.surface,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: 'Tajawal',
    scaffoldBackgroundColor: AppColors.bg,
    // The bar sits on the page ground itself: no panel, no line under it.
    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.bg,
      foregroundColor: AppColors.text,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(fontFamily: 'Tajawal', fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.text),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.surface,
      indicatorColor: AppColors.primary.withValues(alpha: 0.12),
      surfaceTintColor: Colors.transparent,
      labelTextStyle: WidgetStateProperty.all(
          const TextStyle(fontFamily: 'Tajawal', fontSize: 12, fontWeight: FontWeight.w500)),
    ),
    // White fields with a hairline and a generous radius, never a heavy box.
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surface,
      hintStyle: TextStyle(color: AppColors.muted, fontSize: 13),
      labelStyle: TextStyle(color: AppColors.muted, fontSize: 13),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: AppColors.primary, width: 1.4),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        minimumSize: const Size(64, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(fontFamily: 'Tajawal', fontWeight: FontWeight.w800, fontSize: 15),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.primary,
        textStyle: const TextStyle(fontFamily: 'Tajawal', fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.text,
        side: BorderSide(color: AppColors.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontFamily: 'Tajawal', fontWeight: FontWeight.w700),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: darkMode.value ? const Color(0xFF1F2C36) : const Color(0xFF2C3339),
      contentTextStyle: const TextStyle(fontFamily: 'Tajawal', color: Color(0xFFF3F6F8), fontSize: 13.5),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      insetPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
    ),
    dividerTheme: DividerThemeData(color: AppColors.border, space: 1),
    // His chrome has no shadow ring under the floating buttons: the default
    // Material elevation drew a heavy dark halo on every one of them.
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      elevation: 0,
      focusElevation: 0,
      hoverElevation: 0,
      highlightElevation: 0,
      backgroundColor: AppColors.primary,
      foregroundColor: Colors.white,
      extendedTextStyle: const TextStyle(fontFamily: 'Tajawal', fontWeight: FontWeight.w700, fontSize: 14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
  );
}

TextStyle numStyle({double size = 14, FontWeight? weight, Color? color}) => TextStyle(
      fontFamily: 'Tajawal',
      fontSize: size,
      fontWeight: weight,
      color: color ?? AppColors.text,
      fontFeatures: _tabular,
    );

/// The reference language the teacher asked for: a pale page, a white card
/// with a generous radius and a soft shadow, deep teal for what is chosen and
/// for the one action that matters, and pale blue for quiet marks.
const kRefPage = Color(0xFFF1F3F6);
const kRefCard = Color(0xFFFFFFFF);
const kRefTeal = Color(0xFF0E6E96);
const kRefTealDeep = Color(0xFF0A5C7D);
const kRefPale = Color(0xFFDDEBF4);
const kRefSoft = Color(0xFFF3F5F7);
const kRefInk = Color(0xFF14202B);
const kRefMuted = Color(0xFF7A8794);
const kRefLine = Color(0xFFE3E8ED);
