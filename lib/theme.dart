import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppColors {
  static const bg = Color(0xFFF8FAFC);
  static const surface = Color(0xFFFFFFFF);
  static const border = Color(0xFFE2E8F0);
  static const primary = Color(0xFF0A7BA6);
  static const text = Color(0xFF0F172A);
  static const muted = Color(0xFF64748B);
  static const good = Color(0xFF15803D);
  static const warn = Color(0xFFB45309);
  static const bad = Color(0xFFB91C1C);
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
    primary: AppColors.primary,
    surface: AppColors.surface,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: 'Tajawal',
    scaffoldBackgroundColor: bg ?? AppColors.bg,
    appBarTheme: const AppBarTheme(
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
        borderSide: const BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AppColors.border),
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
    dividerTheme: const DividerThemeData(color: AppColors.border, space: 1),
  );
}

TextStyle numStyle({double size = 14, FontWeight? weight, Color? color}) => TextStyle(
      fontFamily: 'Tajawal',
      fontSize: size,
      fontWeight: weight,
      color: color ?? AppColors.text,
      fontFeatures: _tabular,
    );
