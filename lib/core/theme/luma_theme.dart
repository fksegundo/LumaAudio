import 'package:flutter/material.dart';

/// Visual identity aligned with the LumaPlay design system (obsidian + luminous prism).
class LumaColors {
  static const Color background = Color(0xFF070A10);
  static const Color surface = Color(0xFF101522);
  static const Color surfaceElevated = Color(0xFF161D2E);
  static const Color surfaceHighlight = Color(0xFF1E293B);
  static const Color divider = Color(0xFF232F46);

  static const Color accent = Color(0xFF38BDF8); // Sky
  static const Color accentStrong = Color(0xFF0EA5E9);
  static const Color accentDark = Color(0xFF0284C7);
  static const Color cyan = Color(0xFF22D3EE);
  static const Color indigo = Color(0xFF6366F1);

  static const Color textPrimary = Color(0xFFF8FAFC);
  static const Color textSecondary = Color(0xFF94A3B8);
  static const Color textMuted = Color(0xFF64748B);

  static const Color success = Color(0xFF22C55E);
  static const Color error = Color(0xFFEF4444);
  static const Color warning = Color(0xFFFACC15);

  static const LinearGradient brandGradient = LinearGradient(
    colors: [indigo, accent, cyan],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}

class LumaTheme {
  static ThemeData dark() {
    const colorScheme = ColorScheme.dark(
      primary: LumaColors.accent,
      onPrimary: Color(0xFF04101C),
      secondary: LumaColors.indigo,
      onSecondary: Colors.white,
      surface: LumaColors.surface,
      onSurface: LumaColors.textPrimary,
      error: LumaColors.error,
      onError: Colors.white,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: LumaColors.background,
      canvasColor: LumaColors.background,
      cardColor: LumaColors.surface,
      dividerColor: LumaColors.divider,
      appBarTheme: const AppBarTheme(
        backgroundColor: LumaColors.background,
        foregroundColor: LumaColors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: LumaColors.textPrimary,
          fontSize: 22,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.4,
        ),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: LumaColors.background,
        selectedItemColor: LumaColors.accent,
        unselectedItemColor: LumaColors.textSecondary,
        type: BottomNavigationBarType.fixed,
        elevation: 0,
        selectedLabelStyle: TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
        unselectedLabelStyle: TextStyle(fontSize: 11),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: LumaColors.surface,
        modalBackgroundColor: LumaColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: LumaColors.surfaceElevated,
        selectedColor: LumaColors.accent,
        labelStyle: const TextStyle(color: LumaColors.textPrimary, fontSize: 13),
        secondaryLabelStyle: const TextStyle(
          color: Color(0xFF04101C),
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        side: const BorderSide(color: LumaColors.divider, width: 0.7),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: LumaColors.surfaceElevated,
        hintStyle: const TextStyle(color: LumaColors.textSecondary),
        prefixIconColor: LumaColors.textSecondary,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: LumaColors.divider),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: LumaColors.divider),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: LumaColors.accent, width: 1.4),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: LumaColors.accent,
        inactiveTrackColor: Colors.white24,
        thumbColor: LumaColors.textPrimary,
        overlayColor: LumaColors.accent.withValues(alpha: 0.2),
        trackHeight: 3,
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: LumaColors.surfaceElevated,
        contentTextStyle: const TextStyle(color: LumaColors.textPrimary),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: const BorderSide(color: LumaColors.divider),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: LumaColors.accent,
          foregroundColor: const Color(0xFF04101C),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: LumaColors.textPrimary,
          side: const BorderSide(color: LumaColors.divider),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        ),
      ),
      textTheme: const TextTheme(
        headlineMedium: TextStyle(
          color: LumaColors.textPrimary,
          fontSize: 26,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.6,
        ),
        titleLarge: TextStyle(
          color: LumaColors.textPrimary,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
        titleMedium: TextStyle(
          color: LumaColors.textPrimary,
          fontSize: 16,
          fontWeight: FontWeight.w600,
        ),
        bodyMedium: TextStyle(
          color: LumaColors.textPrimary,
          fontSize: 14,
        ),
        bodySmall: TextStyle(
          color: LumaColors.textSecondary,
          fontSize: 12,
        ),
      ),
    );
  }
}
