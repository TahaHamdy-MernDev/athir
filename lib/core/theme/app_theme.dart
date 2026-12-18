import 'package:material_ui/material_ui.dart';

/// Athir (أثير) dark obsidian brand palette — extracted directly from Athir Brand Identity v2.
class AthirColors {
  static const bg = Color(0xFF0F1114);
  static const surface = Color(0xFF16181C);
  static const surfaceElevated = Color(0xFF20242A);
  static const border = Color(0xFF2B3038);

  static const accent = Color(0xFF2A9D8F);
  static const accentSoft = Color(0x262A9D8F); // 15% opacity
  static const onAccent = Color(0xFF0A1514);

  static const textPrimary = Color(0xFFECEEF1);
  static const textMuted = Color(0xFF9AA1AB);

  static const success = Color(0xFF4CAF8A);
  static const successSoft = Color(0x224CAF8A);

  static const warning = Color(0xFFD9A441);
  static const warningSoft = Color(0x22D9A441);

  static const danger = Color(0xFFD96B6B);
  static const dangerBg = Color(0xFF1A0D0D);
  static const dangerBorder = Color(0x55D96B6B);
}

class AthirTheme {
  static const fontArabic = 'IBMPlexSansArabic';
  static const fontMono = 'JetBrainsMono';

  static TextStyle mono({
    double size = 13,
    FontWeight weight = FontWeight.w500,
    Color color = AthirColors.textPrimary,
  }) {
    return TextStyle(
      fontFamily: fontMono,
      fontSize: size,
      fontWeight: weight,
      color: color,
    );
  }

  static ThemeData dark() {
    const scheme = ColorScheme.dark(
      primary: AthirColors.accent,
      onPrimary: AthirColors.onAccent,
      secondary: AthirColors.accent,
      onSecondary: AthirColors.onAccent,
      surface: AthirColors.surface,
      onSurface: AthirColors.textPrimary,
      onSurfaceVariant: AthirColors.textMuted,
      outline: AthirColors.border,
      error: AthirColors.danger,
      onError: AthirColors.textPrimary,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      fontFamily: fontArabic,
      colorScheme: scheme,
      scaffoldBackgroundColor: AthirColors.bg,
      dividerColor: AthirColors.border,
      dividerTheme: const DividerThemeData(
        color: AthirColors.border,
        thickness: 1,
        space: 1,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AthirColors.bg,
        foregroundColor: AthirColors.textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontFamily: fontArabic,
          color: AthirColors.textPrimary,
          fontSize: 18,
          fontWeight: FontWeight.w600,
        ),
      ),
      cardTheme: CardThemeData(
        color: AthirColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: AthirColors.border, width: 1),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AthirColors.surface,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        hintStyle: const TextStyle(
          fontFamily: fontArabic,
          color: AthirColors.textMuted,
          fontSize: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AthirColors.border, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AthirColors.border, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AthirColors.accent, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AthirColors.danger, width: 1),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AthirColors.accent,
          foregroundColor: AthirColors.onAccent,
          disabledBackgroundColor: AthirColors.surfaceElevated,
          disabledForegroundColor: AthirColors.textMuted,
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
          foregroundColor: AthirColors.textPrimary,
          backgroundColor: AthirColors.surface,
          side: const BorderSide(color: AthirColors.border, width: 1),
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
              ? AthirColors.onAccent
              : AthirColors.textMuted,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? AthirColors.accent
              : AthirColors.surfaceElevated,
        ),
        trackOutlineColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? Colors.transparent
              : AthirColors.border,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AthirColors.surfaceElevated,
        contentTextStyle: const TextStyle(
          fontFamily: fontArabic,
          color: AthirColors.textPrimary,
          fontSize: 13,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: AthirColors.border),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AthirColors.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AthirColors.border),
        ),
      ),
    );
  }
}
