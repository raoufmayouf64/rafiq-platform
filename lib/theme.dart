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
  static Color get bg => _d ? const Color(0xFF0B1620) : const Color(0xFFF8FAFC);
  static Color get surface => _d ? const Color(0xFF13222E) : const Color(0xFFFFFFFF);
  static Color get soft => _d ? const Color(0xFF1A2C3A) : const Color(0xFFF6F9FB);
  static Color get border => _d ? const Color(0xFF254053) : const Color(0xFFE2E8F0);
  static Color get primary => _d ? const Color(0xFF2FA8D8) : const Color(0xFF0A7BA6);
  static Color get text => _d ? const Color(0xFFE8F0F5) : const Color(0xFF0F172A);
  static Color get muted => _d ? const Color(0xFF9DB0BF) : const Color(0xFF64748B);
  static Color get good => _d ? const Color(0xFF4ADE80) : const Color(0xFF15803D);
  static Color get warn => _d ? const Color(0xFFFBBF24) : const Color(0xFFB45309);
  static Color get bad => _d ? const Color(0xFFF87171) : const Color(0xFFB91C1C);
}

const _tabular = [FontFeature.tabularFigures()];

/// Page background choices (settings). The first is the original.
const kBgChoices = <(String, Color)>[
  ('رمادي فاتح', Color(0xFFF8FAFC)),
  ('أبيض', Color(0xFFFFFFFF)),
  ('أزرق فاتح', Color(0xFFEAF4FA)),
  ('أخضر مائي', Color(0xFFE8F6F3)),
  ('كريمي', Color(0xFFFBF7EE)),
  ('وردي فاتح', Color(0xFFFBEFF2)),
];

/// Current page background. Saved on the device, applied app-wide.
final ValueNotifier<Color> bgColor = ValueNotifier(AppColors.bg);
const _bgKey = 'bg_color_v1';

Future<void> loadBgColor() async {
  try {
    final v = (await SharedPreferences.getInstance()).getInt(_bgKey);
    if (v != null) bgColor.value = Color(v);
  } catch (_) {}
}

Future<void> setBgColor(Color c) async {
  bgColor.value = c;
  try {
    await (await SharedPreferences.getInstance()).setInt(_bgKey, c.toARGB32());
  } catch (_) {}
}

ThemeData buildTheme([Color? bg]) {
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
    scaffoldBackgroundColor: darkMode.value ? AppColors.bg : (bg ?? AppColors.bg),
    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.surface,
      foregroundColor: AppColors.text,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      shape: Border(bottom: BorderSide(color: AppColors.border)),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.surface,
      indicatorColor: AppColors.primary.withValues(alpha: 0.12),
      surfaceTintColor: Colors.transparent,
      labelTextStyle: WidgetStateProperty.all(
          const TextStyle(fontFamily: 'Tajawal', fontSize: 12, fontWeight: FontWeight.w500)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: AppColors.border),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.primary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        textStyle: const TextStyle(fontFamily: 'Tajawal', fontWeight: FontWeight.w700),
      ),
    ),
    dividerTheme: DividerThemeData(color: AppColors.border, space: 1),
  );
}

TextStyle numStyle({double size = 14, FontWeight? weight, Color? color}) => TextStyle(
      fontFamily: 'Tajawal',
      fontSize: size,
      fontWeight: weight,
      color: color ?? AppColors.text,
      fontFeatures: _tabular,
    );
