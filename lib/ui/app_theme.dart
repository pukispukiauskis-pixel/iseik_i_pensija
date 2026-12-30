import 'package:material_ui/material_ui.dart';

/// Deep OLED / Neon arcade color palette for Kripto Banga (Crypto Wave).
class AppColors {
  const AppColors._();

  static const Color background = Color(0xFF050811);
  static const Color surface = Color(0xFF0B1120);
  static const Color surfaceElevated = Color(0xFF131C31);
  static const Color border = Color(0xFF202D47);

  static const Color textPrimary = Color(0xFFF4F7FF);
  static const Color textSecondary = Color(0xFF94A3B8);

  static const Color profit = Color(0xFF10B981);
  static const Color loss = Color(0xFFF43F5E);
  static const Color cyan = Color(0xFF22D3EE);
  static const Color gold = Color(0xFFFACC15);
}

/// High-contrast OLED Dark Mode theme optimized for mobile and desktop.
class AppTheme {
  const AppTheme._();

  static ThemeData get darkTheme {
    const scheme = ColorScheme.dark(
      primary: AppColors.cyan,
      secondary: AppColors.profit,
      error: AppColors.loss,
      surface: AppColors.surface,
      onPrimary: Color(0xFF04101A),
      onSecondary: Color(0xFF04140B),
      onSurface: AppColors.textPrimary,
      onError: Colors.white,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.background,
    );
  }
}
