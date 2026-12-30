import 'package:material_ui/material_ui.dart';

/// Deep OLED / Neon color tokens for Juodoji Gulbė (Black Swan).
class AppColors {
  const AppColors._();

  static const Color background = Color(0xFF060913);
  static const Color surface = Color(0xFF0D1322);
  static const Color surfaceElevated = Color(0xFF151E33);
  static const Color border = Color(0xFF23304A);

  static const Color textPrimary = Color(0xFFF4F7FF);
  static const Color textSecondary = Color(0xFF94A3B8);

  static const Color cyan = Color(0xFF22D3EE);
  static const Color gold = Color(0xFFFACC15);
  static const Color crimson = Color(0xFFF43F5E);
  static const Color emerald = Color(0xFF10B981);
  static const Color violet = Color(0xFFA855F7);
}

/// High-contrast OLED Dark Mode theme for desktop and mobile.
class AppTheme {
  const AppTheme._();

  static ThemeData get darkTheme {
    const scheme = ColorScheme.dark(
      primary: AppColors.cyan,
      secondary: AppColors.gold,
      error: AppColors.crimson,
      surface: AppColors.surface,
      onPrimary: Color(0xFF04101A),
      onSecondary: Color(0xFF1C1302),
      onSurface: AppColors.textPrimary,
      onError: Colors.white,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.background,
      cardTheme: CardThemeData(
        color: AppColors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: AppColors.border, width: 1.1),
        ),
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: AppColors.surfaceElevated,
        contentTextStyle: TextStyle(color: AppColors.textPrimary),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
