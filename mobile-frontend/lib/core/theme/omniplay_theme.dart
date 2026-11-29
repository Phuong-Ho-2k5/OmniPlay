import 'package:material_ui/material_ui.dart';

abstract final class OmniColors {
  static const Color primary = Color(0xFF6246EA);
  static const Color onPrimary = Color(0xFFFFFFFF);
  static const Color primaryContainer = Color(0xFFEDE8FF);
  static const Color onPrimaryContainer = Color(0xFF28197A);

  static const Color secondary = Color(0xFF4F3CC9);
  static const Color secondaryContainer = Color(0xFFF2EEFF);
  static const Color onSecondaryContainer = Color(0xFF2B1F73);

  static const Color background = Color(0xFFFAF9FE);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceVariant = Color(0xFFF3F0FA);
  static const Color outline = Color(0xFFE5E0F5);

  static const Color textPrimary = Color(0xFF1A152E);
  static const Color textSecondary = Color(0xFF665E7A);

  static const Color success = Color(0xFF1F8A70);
  static const Color successContainer = Color(0xFFE5F6F1);

  static const Color danger = Color(0xFFD6335C);
  static const Color dangerContainer = Color(0xFFFCE8EC);
  static const Color onDangerContainer = Color(0xFF7A122E);
}

abstract final class OmniPlayTheme {
  static ThemeData light() {
    final base = ColorScheme.fromSeed(
      seedColor: OmniColors.primary,
      brightness: Brightness.light,
    );
    final colorScheme = base.copyWith(
      primary: OmniColors.primary,
      onPrimary: OmniColors.onPrimary,
      primaryContainer: OmniColors.primaryContainer,
      onPrimaryContainer: OmniColors.onPrimaryContainer,
      secondary: OmniColors.secondary,
      secondaryContainer: OmniColors.secondaryContainer,
      onSecondaryContainer: OmniColors.onSecondaryContainer,
      surface: OmniColors.surface,
      onSurface: OmniColors.textPrimary,
      onSurfaceVariant: OmniColors.textSecondary,
      surfaceContainerLowest: OmniColors.surface,
      surfaceContainerLow: OmniColors.background,
      surfaceContainer: OmniColors.surfaceVariant,
      surfaceContainerHigh: OmniColors.primaryContainer,
      surfaceContainerHighest: OmniColors.surfaceVariant,
      outline: OmniColors.outline,
      outlineVariant: OmniColors.outline,
      error: OmniColors.danger,
      onError: OmniColors.onPrimary,
      errorContainer: OmniColors.dangerContainer,
      onErrorContainer: OmniColors.onDangerContainer,
    );

    final inputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: OmniColors.outline),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: OmniColors.background,
      appBarTheme: const AppBarTheme(
        backgroundColor: OmniColors.background,
        foregroundColor: OmniColors.textPrimary,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: OmniColors.textPrimary,
          fontSize: 22,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
      ),
      cardTheme: CardThemeData(
        color: OmniColors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: OmniColors.outline),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          side: const BorderSide(color: OmniColors.outline),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: OmniColors.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: inputBorder,
        enabledBorder: inputBorder,
        focusedBorder: inputBorder.copyWith(
          borderSide: const BorderSide(color: OmniColors.primary, width: 1.6),
        ),
        errorBorder: inputBorder.copyWith(
          borderSide: const BorderSide(color: OmniColors.danger),
        ),
        focusedErrorBorder: inputBorder.copyWith(
          borderSide: const BorderSide(color: OmniColors.danger, width: 1.6),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: OmniColors.surface,
        selectedColor: OmniColors.primaryContainer,
        side: const BorderSide(color: OmniColors.outline),
        shape: const StadiumBorder(),
        labelStyle: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: OmniColors.textPrimary,
        ),
        secondaryLabelStyle: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: OmniColors.primary,
        ),
        showCheckmark: false,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: OmniColors.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: OmniColors.primaryContainer,
        elevation: 0,
        height: 68,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? OmniColors.primary : OmniColors.textSecondary,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 22,
            color: selected ? OmniColors.primary : OmniColors.textSecondary,
          );
        }),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: OmniColors.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: OmniColors.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: OmniColors.textPrimary,
        contentTextStyle: const TextStyle(color: OmniColors.onPrimary),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: OmniColors.primary,
        linearTrackColor: OmniColors.primaryContainer,
      ),
    );
  }
}
