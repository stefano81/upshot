/// App-wide Material 3 theme derived from the Millennium Archers
/// logo: deep black surfaces, brushed gold (`#AB905E`) accents, and
/// crisp white typography/highlights.
library;

import 'package:material_ui/material_ui.dart';

/// Brushed gold sampled from the logo's rings, fletching, and wordmark.
const Color brandGold = Color(0xFFAB905E);

/// Deepened antique gold for WCAG AA contrast on light surfaces.
const Color brandGoldDark = Color(0xFF7A6134);

/// Rich obsidian black from the logo background.
const Color brandBlack = Color(0xFF0E0E0E);

/// Crisp off-white from the logo's owl and target center.
const Color brandWhite = Color(0xFFF5F4F0);

abstract final class AppTheme {
  static final ThemeData light = _buildTheme(_lightColorScheme);
  static final ThemeData dark = _buildTheme(_darkColorScheme);

  static final ColorScheme _lightColorScheme =
      ColorScheme.fromSeed(
        seedColor: brandGold,
        brightness: Brightness.light,
      ).copyWith(
        primary: brandGoldDark,
        onPrimary: Colors.white,
        primaryContainer: const Color(0xFFEFE4CE),
        onPrimaryContainer: const Color(0xFF2A200E),
        secondary: const Color(0xFF1C1C1C),
        onSecondary: Colors.white,
        secondaryContainer: const Color(0xFFE4E2DD),
        onSecondaryContainer: const Color(0xFF1C1C1C),
        tertiary: brandGold,
        onTertiary: const Color(0xFF141414),
        tertiaryContainer: const Color(0xFFF4ECDA),
        onTertiaryContainer: const Color(0xFF2A200E),
        surface: const Color(0xFFFAF9F6),
        onSurface: const Color(0xFF161616),
        onSurfaceVariant: const Color(0xFF4E4B45),
        surfaceContainerLowest: Colors.white,
        surfaceContainerLow: const Color(0xFFF3F1EC),
        surfaceContainer: const Color(0xFFECE9E2),
        surfaceContainerHigh: const Color(0xFFE5E1D8),
        surfaceContainerHighest: const Color(0xFFDDD8CE),
        outline: const Color(0xFF7A766E),
        outlineVariant: const Color(0xFFD4D0C7),
      );

  static final ColorScheme _darkColorScheme =
      ColorScheme.fromSeed(
        seedColor: brandGold,
        brightness: Brightness.dark,
      ).copyWith(
        primary: brandGold,
        onPrimary: const Color(0xFF111111),
        primaryContainer: const Color(0xFF362D1D),
        onPrimaryContainer: const Color(0xFFEDE0C8),
        secondary: const Color(0xFFE6E1D6),
        onSecondary: const Color(0xFF141414),
        secondaryContainer: const Color(0xFF2A2926),
        onSecondaryContainer: const Color(0xFFF2EFE9),
        tertiary: const Color(0xFFD4B475),
        onTertiary: const Color(0xFF141414),
        tertiaryContainer: const Color(0xFF40341D),
        onTertiaryContainer: const Color(0xFFF4E6C8),
        surface: brandBlack,
        onSurface: brandWhite,
        onSurfaceVariant: const Color(0xFFB8B3A8),
        surfaceContainerLowest: const Color(0xFF080808),
        surfaceContainerLow: const Color(0xFF161616),
        surfaceContainer: const Color(0xFF1D1D1D),
        surfaceContainerHigh: const Color(0xFF242424),
        surfaceContainerHighest: const Color(0xFF2C2C2C),
        outline: const Color(0xFF8C867B),
        outlineVariant: const Color(0xFF33312C),
      );

  static ThemeData _buildTheme(ColorScheme colorScheme) {
    return ThemeData(
      colorScheme: colorScheme,
      scaffoldBackgroundColor: colorScheme.surface,
      appBarTheme: AppBarTheme(
        backgroundColor: colorScheme.surface,
        foregroundColor: colorScheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 1,
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: CardThemeData(
        color: colorScheme.surfaceContainerLow,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: colorScheme.outlineVariant),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colorScheme.surfaceContainerHigh,
      ),
      dividerTheme: DividerThemeData(color: colorScheme.outlineVariant),
    );
  }
}
