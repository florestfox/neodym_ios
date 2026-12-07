import 'package:material_ui/material_ui.dart';
import 'package:neodym/models/theme_settings.dart';

/// Default obsidian & neon fallback tokens for Neodym.
abstract final class NeodymColors {
  static const Color voidBlack = Color(0xFF06080E);
  static const Color deepSpace = Color(0xFF0C101B);
  static const Color surface = Color(0xFF131929);
  static const Color surfaceElevated = Color(0xFF1A2236);

  static const Color borderSubtle = Color(0xFF232D45);

  static const Color cyan = Color(0xFF00E5FF);
  static const Color electricViolet = Color(0xFF8B5CF6);
  static const Color plasmaMagenta = Color(0xFFFF2E93);
  static const Color mintGlow = Color(0xFF2EF2B8);
  static const Color hiResGold = Color(0xFFFFD166);

  static const Color textPrimary = Color(0xFFF3F6FF);
  static const Color textSecondary = Color(0xFF98A6C7);
  static const Color textMuted = Color(0xFF5F6E91);

  static const LinearGradient primaryGradient = LinearGradient(
    colors: [cyan, electricViolet],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}

abstract final class NeodymTheme {
  static ThemeData fromPalette(NeodymPalette palette) {
    final brightness = palette.isLight ? Brightness.light : Brightness.dark;
    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: palette.primary,
      onPrimary: palette.onPrimary,
      secondary: palette.secondary,
      onSecondary: palette.isLight ? Colors.white : const Color(0xFFF3F6FF),
      tertiary: palette.tertiary,
      onTertiary: Colors.white,
      error: const Color(0xFFFF5A79),
      onError: Colors.white,
      surface: palette.surface,
      onSurface: palette.textPrimary,
      surfaceContainerHighest: palette.isLight
          ? const Color(0xFFE2E8F0)
          : const Color(0xFF1E263D),
      outline: palette.borderSubtle,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: palette.hasCustomWallpaper
          ? Colors.transparent
          : palette.backgroundMid,
      splashColor: palette.primary.withValues(alpha: 0.14),
      highlightColor: palette.secondary.withValues(alpha: 0.08),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        foregroundColor: palette.textPrimary,
        titleTextStyle: TextStyle(
          color: palette.textPrimary,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.5,
        ),
      ),
      textTheme: TextTheme(
        headlineMedium: TextStyle(
          color: palette.textPrimary,
          fontSize: 26,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
        titleLarge: TextStyle(
          color: palette.textPrimary,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
        ),
        titleMedium: TextStyle(
          color: palette.textPrimary,
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
        bodyMedium: TextStyle(
          color: palette.textSecondary,
          fontSize: 13.5,
          fontWeight: FontWeight.w400,
        ),
        bodySmall: TextStyle(
          color: palette.textMuted,
          fontSize: 12,
          fontWeight: FontWeight.w500,
        ),
        labelMedium: TextStyle(
          color: palette.textPrimary,
          fontSize: 12,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.6,
        ),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: palette.primary,
        inactiveTrackColor: palette.textMuted.withValues(alpha: 0.25),
        thumbColor: palette.isLight ? palette.primary : Colors.white,
        overlayColor: palette.primary.withValues(alpha: 0.2),
        trackHeight: switch (palette.uiStyle) {
          NeodymUiStyle.materialTonal => 6.0,
          NeodymUiStyle.cleanMinimalist => 2.0,
          NeodymUiStyle.amoledPureBlack => 3.0,
          NeodymUiStyle.ytMusicModern || NeodymUiStyle.liquidGlass => 4.0,
        },
        thumbShape: RoundSliderThumbShape(
          enabledThumbRadius: switch (palette.uiStyle) {
            NeodymUiStyle.materialTonal => 7.5,
            NeodymUiStyle.cleanMinimalist => 4.5,
            NeodymUiStyle.ytMusicModern ||
            NeodymUiStyle.liquidGlass ||
            NeodymUiStyle.amoledPureBlack => 6.5,
          },
        ),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
      ),
      iconTheme: IconThemeData(color: palette.textPrimary),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return palette.onPrimary;
          return palette.textSecondary;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return palette.primary;
          return palette.textMuted.withValues(alpha: 0.25);
        }),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: palette.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(
            palette.geometry.resolveCardRadius(24),
          ),
          side: palette.uiStyle == NeodymUiStyle.materialTonal
              ? BorderSide.none
              : BorderSide(
                  color: palette.borderSubtle,
                  width: palette.uiStyle == NeodymUiStyle.amoledPureBlack ||
                          palette.uiStyle == NeodymUiStyle.cleanMinimalist
                      ? 1.2
                      : 0.9,
                ),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.transparent,
        modalBackgroundColor: Colors.transparent,
        elevation: 0,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: palette.surface,
        contentTextStyle: TextStyle(color: palette.textPrimary),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(
            palette.geometry.resolveCardRadius(14),
          ),
          side: palette.uiStyle == NeodymUiStyle.materialTonal
              ? BorderSide.none
              : BorderSide(
                  color: palette.primary.withValues(
                    alpha: palette.uiStyle == NeodymUiStyle.cleanMinimalist
                        ? 0.65
                        : 0.4,
                  ),
                ),
        ),
      ),
    );
  }

  static ThemeData get darkTheme =>
      fromPalette(NeodymPalette.resolve(const NeodymThemeSettings()));
}
