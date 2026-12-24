import 'package:flutter/material.dart';

/// Tokens de cores exclusivos da identidade visual NOVA AI.
@immutable
class NovaColors extends ThemeExtension<NovaColors> {
  final Color background;
  final Color surface;
  final Color surfaceElevated;
  final Color border;
  final Color primary;
  final Color primarySoft;
  final Color accent;
  final Color userBubble;
  final Color userBubbleText;
  final Color assistantBubble;
  final Color codeBackground;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color danger;
  final Color success;

  const NovaColors({
    required this.background,
    required this.surface,
    required this.surfaceElevated,
    required this.border,
    required this.primary,
    required this.primarySoft,
    required this.accent,
    required this.userBubble,
    required this.userBubbleText,
    required this.assistantBubble,
    required this.codeBackground,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.danger,
    required this.success,
  });

  static const dark = NovaColors(
    background: Color(0xFF090B12),
    surface: Color(0xFF101420),
    surfaceElevated: Color(0xFF171D2E),
    border: Color(0xFF232C42),
    primary: Color(0xFF7C5CFF),
    primarySoft: Color(0x287C5CFF),
    accent: Color(0xFF22D3EE),
    userBubble: Color(0xFF7C5CFF),
    userBubbleText: Color(0xFFFFFFFF),
    assistantBubble: Color(0xFF131926),
    codeBackground: Color(0xFF0B0F1A),
    textPrimary: Color(0xFFF3F6FC),
    textSecondary: Color(0xFFB3BDD4),
    textMuted: Color(0xFF75829E),
    danger: Color(0xFFF87171),
    success: Color(0xFF34D399),
  );

  static const light = NovaColors(
    background: Color(0xFFF5F7FC),
    surface: Color(0xFFFFFFFF),
    surfaceElevated: Color(0xFFEEF2FA),
    border: Color(0xFFDCE3F0),
    primary: Color(0xFF5B3DF5),
    primarySoft: Color(0x185B3DF5),
    accent: Color(0xFF0891B2),
    userBubble: Color(0xFF5B3DF5),
    userBubbleText: Color(0xFFFFFFFF),
    assistantBubble: Color(0xFFFFFFFF),
    codeBackground: Color(0xFF0F172A),
    textPrimary: Color(0xFF0F172A),
    textSecondary: Color(0xFF475569),
    textMuted: Color(0xFF64748B),
    danger: Color(0xFFDC2626),
    success: Color(0xFF059669),
  );

  @override
  NovaColors copyWith({
    Color? background,
    Color? surface,
    Color? surfaceElevated,
    Color? border,
    Color? primary,
    Color? primarySoft,
    Color? accent,
    Color? userBubble,
    Color? userBubbleText,
    Color? assistantBubble,
    Color? codeBackground,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? danger,
    Color? success,
  }) {
    return NovaColors(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      border: border ?? this.border,
      primary: primary ?? this.primary,
      primarySoft: primarySoft ?? this.primarySoft,
      accent: accent ?? this.accent,
      userBubble: userBubble ?? this.userBubble,
      userBubbleText: userBubbleText ?? this.userBubbleText,
      assistantBubble: assistantBubble ?? this.assistantBubble,
      codeBackground: codeBackground ?? this.codeBackground,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      danger: danger ?? this.danger,
      success: success ?? this.success,
    );
  }

  @override
  NovaColors lerp(ThemeExtension<NovaColors>? other, double t) {
    if (other is! NovaColors) return this;
    return NovaColors(
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t)!,
      border: Color.lerp(border, other.border, t)!,
      primary: Color.lerp(primary, other.primary, t)!,
      primarySoft: Color.lerp(primarySoft, other.primarySoft, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      userBubble: Color.lerp(userBubble, other.userBubble, t)!,
      userBubbleText: Color.lerp(userBubbleText, other.userBubbleText, t)!,
      assistantBubble: Color.lerp(assistantBubble, other.assistantBubble, t)!,
      codeBackground: Color.lerp(codeBackground, other.codeBackground, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      success: Color.lerp(success, other.success, t)!,
    );
  }
}

class NovaTheme {
  static ThemeData dark() => _build(Brightness.dark, NovaColors.dark);
  static ThemeData light() => _build(Brightness.light, NovaColors.light);

  static ThemeData _build(Brightness brightness, NovaColors c) {
    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: c.primary,
      onPrimary: Colors.white,
      secondary: c.accent,
      onSecondary: Colors.white,
      error: c.danger,
      onError: Colors.white,
      surface: c.surface,
      onSurface: c.textPrimary,
      surfaceContainerHighest: c.surfaceElevated,
      outline: c.border,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: c.background,
      extensions: [c],
      appBarTheme: AppBarTheme(
        backgroundColor: c.background,
        foregroundColor: c.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      drawerTheme: DrawerThemeData(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: c.border),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: c.surfaceElevated,
        contentTextStyle: TextStyle(color: c.textPrimary),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: c.border),
        ),
      ),
      dividerTheme: DividerThemeData(color: c.border, thickness: 1, space: 1),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.surfaceElevated,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: c.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: c.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: c.primary, width: 1.5),
        ),
      ),
    );
  }
}

extension NovaThemeContext on BuildContext {
  NovaColors get nova => Theme.of(this).extension<NovaColors>()!;
}
