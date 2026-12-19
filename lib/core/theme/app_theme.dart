import 'package:material_ui/material_ui.dart';

/// Athir (أثير) brand palette supporting both Dark Obsidian (default) and Clean Light mode.
class AthirColors {
  static bool isDark = true;

  static Color get bg =>
      isDark ? const Color(0xFF0F1114) : const Color(0xFFF4F6F8);
  static Color get surface =>
      isDark ? const Color(0xFF16181C) : const Color(0xFFFFFFFF);
  static Color get surfaceElevated =>
      isDark ? const Color(0xFF20242A) : const Color(0xFFEDF0F4);
  static Color get border =>
      isDark ? const Color(0xFF2B3038) : const Color(0xFFDCE1E7);

  static const accent = Color(0xFF2A9D8F);
  static const accentSoft = Color(0x262A9D8F);
  static Color get onAccent =>
      isDark ? const Color(0xFF0A1514) : const Color(0xFFFFFFFF);

  static Color get textPrimary =>
      isDark ? const Color(0xFFECEEF1) : const Color(0xFF14181F);
  static Color get textMuted =>
      isDark ? const Color(0xFF9AA1AB) : const Color(0xFF5D6673);

  static Color get success =>
      isDark ? const Color(0xFF4CAF8A) : const Color(0xFF1D7F5D);
  static Color get successSoft =>
      isDark ? const Color(0x224CAF8A) : const Color(0x1E1D7F5D);

  static Color get warning =>
      isDark ? const Color(0xFFD9A441) : const Color(0xFFB37A14);
  static Color get warningSoft =>
      isDark ? const Color(0x22D9A441) : const Color(0x1FB37A14);

  static Color get danger =>
      isDark ? const Color(0xFFD96B6B) : const Color(0xFFC23B3B);
  static Color get dangerBg =>
      isDark ? const Color(0xFF1A0D0D) : const Color(0xFFFDF2F2);
  static Color get dangerBorder =>
      isDark ? const Color(0x55D96B6B) : const Color(0x44C23B3B);
}

class AthirTheme {
  static const fontArabic = 'IBMPlexSansArabic';
  static const fontMono = 'JetBrainsMono';

  static TextStyle mono({
    double size = 13,
    FontWeight weight = FontWeight.w500,
    Color? color,
  }) {
    return TextStyle(
      fontFamily: fontMono,
      fontSize: size,
      fontWeight: weight,
      color: color ?? AthirColors.textPrimary,
    );
  }

  static ThemeData dark() => _build(Brightness.dark);
  static ThemeData light() => _build(Brightness.light);

  static ThemeData _build(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final bg = dark ? const Color(0xFF0F1114) : const Color(0xFFF4F6F8);
    final surface = dark ? const Color(0xFF16181C) : const Color(0xFFFFFFFF);
    final surfaceElevated =
        dark ? const Color(0xFF20242A) : const Color(0xFFEDF0F4);
    final border = dark ? const Color(0xFF2B3038) : const Color(0xFFDCE1E7);
    final textPrimary =
        dark ? const Color(0xFFECEEF1) : const Color(0xFF14181F);
    final textMuted = dark ? const Color(0xFF9AA1AB) : const Color(0xFF5D6673);
    final onAccent = dark ? const Color(0xFF0A1514) : const Color(0xFFFFFFFF);
    final danger = dark ? const Color(0xFFD96B6B) : const Color(0xFFC23B3B);

    final scheme = ColorScheme(
      brightness: brightness,
      primary: AthirColors.accent,
      onPrimary: onAccent,
      secondary: AthirColors.accent,
      onSecondary: onAccent,
      surface: surface,
      onSurface: textPrimary,
      onSurfaceVariant: textMuted,
      outline: border,
      error: danger,
      onError: Colors.white,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: fontArabic,
      colorScheme: scheme,
      scaffoldBackgroundColor: bg,
      dividerColor: border,
      dividerTheme: DividerThemeData(
        color: border,
        thickness: 1,
        space: 1,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: bg,
        foregroundColor: textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontFamily: fontArabic,
          color: textPrimary,
          fontSize: 18,
          fontWeight: FontWeight.w600,
        ),
      ),
      cardTheme: CardThemeData(
        color: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: border, width: 1),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        hintStyle: TextStyle(
          fontFamily: fontArabic,
          color: textMuted,
          fontSize: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: border, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: border, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AthirColors.accent, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: danger, width: 1),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AthirColors.accent,
          foregroundColor: onAccent,
          disabledBackgroundColor: surfaceElevated,
          disabledForegroundColor: textMuted,
          minimumSize: const Size.fromHeight(50),
          elevation: 0,
          textStyle: const TextStyle(
            fontFamily: fontArabic,
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: textPrimary,
          backgroundColor: surface,
          side: BorderSide(color: border, width: 1),
          minimumSize: const Size(0, 46),
          textStyle: const TextStyle(
            fontFamily: fontArabic,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AthirColors.accent,
          textStyle: const TextStyle(
            fontFamily: fontArabic,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? onAccent
              : textMuted,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? AthirColors.accent
              : surfaceElevated,
        ),
        trackOutlineColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? Colors.transparent
              : border,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: surfaceElevated,
        contentTextStyle: TextStyle(
          fontFamily: fontArabic,
          color: textPrimary,
          fontSize: 13,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: border),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: border),
        ),
      ),
    );
  }
}
