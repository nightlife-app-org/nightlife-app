import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

import 'tokens.dart';

/// Display face for titles and dates, a legible sans for UI text.
TextTheme _textTheme() {
  final body = GoogleFonts.interTextTheme(ThemeData.dark().textTheme);
  final display = GoogleFonts.spaceGroteskTextTheme(ThemeData.dark().textTheme);
  return body
      .copyWith(
        displayLarge: display.displayLarge,
        displayMedium: display.displayMedium,
        displaySmall: display.displaySmall,
        headlineLarge: display.headlineLarge?.copyWith(
          fontWeight: FontWeight.w700,
        ),
        headlineMedium: display.headlineMedium?.copyWith(
          fontWeight: FontWeight.w700,
        ),
        headlineSmall: display.headlineSmall?.copyWith(
          fontWeight: FontWeight.w700,
        ),
        titleLarge: display.titleLarge?.copyWith(fontWeight: FontWeight.w700),
      )
      .apply(bodyColor: NColors.textPrimary, displayColor: NColors.textPrimary);
}

ThemeData buildDarkTheme() {
  const scheme = ColorScheme.dark(
    primary: NColors.accent,
    onPrimary: NColors.onAccent,
    secondary: NColors.live,
    onSecondary: NColors.onAccent,
    surface: NColors.surface,
    onSurface: NColors.textPrimary,
    surfaceContainerHighest: NColors.surfaceHigh,
    onSurfaceVariant: NColors.textSecondary,
    outline: NColors.outline,
    error: NColors.danger,
  );
  final text = _textTheme();

  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: scheme,
    scaffoldBackgroundColor: NColors.background,
    textTheme: text,
    appBarTheme: AppBarTheme(
      backgroundColor: NColors.background,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: text.titleLarge,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: NColors.surface,
      indicatorColor: NColors.accent.withValues(alpha: 0.18),
      height: 68,
      labelTextStyle: WidgetStatePropertyAll(
        text.labelSmall?.copyWith(fontWeight: FontWeight.w600),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(
          color: s.contains(WidgetState.selected)
              ? NColors.accent
              : NColors.textSecondary,
        ),
      ),
    ),
    cardTheme: const CardThemeData(
      color: NColors.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(NRadius.md)),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: NColors.surfaceHigh,
      selectedColor: NColors.accent.withValues(alpha: 0.22),
      side: const BorderSide(color: NColors.outline),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(NRadius.pill),
      ),
      labelStyle: text.labelLarge,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(NRadius.md),
        ),
        textStyle: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        side: const BorderSide(color: NColors.outline),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(NRadius.md),
        ),
      ),
    ),
    inputDecorationTheme: const InputDecorationTheme(
      filled: true,
      fillColor: NColors.surfaceHigh,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.all(NRadius.md),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.all(NRadius.md),
        borderSide: BorderSide(color: NColors.accent, width: 1.5),
      ),
      hintStyle: TextStyle(color: NColors.textMuted),
    ),
    dividerTheme: const DividerThemeData(color: NColors.outline, space: 1),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}
