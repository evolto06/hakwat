import 'package:flutter/material.dart';

/// "Iron and plates": graphite surfaces with chalk text, and accents taken
/// from calibrated weight plates. Colour only marks state: yellow is what you
/// act on now, green is finished, grey is still to come, red removes things.
abstract final class AppColors {
  /// Iron, the page.
  static const background = Color(0xFF1C1E21);

  /// Steel, cards and sheets.
  static const card = Color(0xFF26292D);

  /// Knurl, input fields and raised controls on a card.
  static const field = Color(0xFF33373C);

  /// Empty plates, selected nav pill, hairlines.
  static const rail = Color(0xFF3A3E43);

  /// Unchecked boxes and other outlines.
  static const outline = Color(0xFF4A4F55);

  /// Chalk, primary text.
  static const textPrimary = Color(0xFFEDEBE6);

  /// Lists of exercises inside a card, a step down from chalk.
  static const textBody = Color(0xFFC4C8CC);

  /// Ash, secondary text.
  static const textSecondary = Color(0xFF9DA2A7);

  /// Plate yellow, the action colour and the set being worked on.
  static const accent = Color(0xFFF4C430);
  static const onAccent = Color(0xFF2B2100);

  /// Plate green, completed sets.
  static const done = Color(0xFF3FB27F);
  static const onDone = Color(0xFF0E2A1C);

  /// Plate red, lightened enough to read as text on steel.
  static const danger = Color(0xFFF0646A);
  static const onDanger = Color(0xFF3B0709);
}

/// Archivo at a point on its weight and width axes. Every text style in the
/// app goes through here, so the variable font draws the real weight rather
/// than a synthesised bold.
TextStyle archivo({
  double? size,
  int weight = 400,
  double width = 100,
  double? height,
  double? letterSpacing,
  Color? color,
  bool tabular = false,
}) {
  return TextStyle(
    fontFamily: AppFonts.family,
    fontSize: size,
    fontWeight: _nearestWeight(weight),
    fontVariations: [
      FontVariation.weight(weight.toDouble()),
      FontVariation.width(width),
    ],
    fontFeatures: tabular ? const [FontFeature.tabularFigures()] : null,
    height: height,
    letterSpacing: letterSpacing,
    color: color,
  );
}

FontWeight _nearestWeight(int weight) =>
    FontWeight.values[((weight / 100).round() - 1).clamp(0, 8)];

abstract final class AppFonts {
  static const family = 'Archivo';

  /// The narrowest cut, used for numbers and big headings.
  static const condensed = 62.0;
}

/// The type scale from the design canvas.
abstract final class AppText {
  /// Month and tab headings.
  static final display = archivo(
    size: 56,
    weight: 800,
    width: AppFonts.condensed,
    height: 0.95,
    letterSpacing: -0.3,
  );

  /// Weights, reps, timers and dates.
  static TextStyle numeral(double size, {Color? color}) => archivo(
    size: size,
    weight: 800,
    width: AppFonts.condensed,
    height: 1,
    color: color,
    tabular: true,
  );

  /// A workout's name at the top of its screen.
  static final title = archivo(size: 24, weight: 750, letterSpacing: -0.2);

  /// Card and row titles.
  static final cardTitle = archivo(size: 17, weight: 700);

  static final body = archivo(size: 16);

  /// Durations, counts and other supporting lines.
  static final meta = archivo(size: 13, color: AppColors.textSecondary);

  static final sectionLabel = archivo(
    size: 15,
    weight: 650,
    color: AppColors.textSecondary,
  );

  static final button = archivo(size: 15, weight: 700);
}

/// Space after the last row of a scrolling screen.
const listBottomPadding = 32.0;

/// Space after the last row where a floating button covers the corner.
const fabBottomPadding = 96.0;

abstract final class AppRadii {
  static const sheet = Radius.circular(24);
  static const card = Radius.circular(18);
  static const control = Radius.circular(12);
  static const field = Radius.circular(10);
  static const plate = Radius.circular(3);
}

/// The one full-width action on a screen or card.
final primaryButtonStyle = FilledButton.styleFrom(
  minimumSize: const Size.fromHeight(56),
  textStyle: archivo(size: 16, weight: 700),
);

ThemeData buildTheme() {
  const scheme = ColorScheme.dark(
    primary: AppColors.accent,
    onPrimary: AppColors.onAccent,
    primaryContainer: AppColors.accent,
    onPrimaryContainer: AppColors.onAccent,
    secondary: AppColors.accent,
    onSecondary: AppColors.onAccent,
    secondaryContainer: AppColors.rail,
    onSecondaryContainer: AppColors.textPrimary,
    tertiary: AppColors.done,
    onTertiary: AppColors.onDone,
    surface: AppColors.background,
    onSurface: AppColors.textPrimary,
    onSurfaceVariant: AppColors.textSecondary,
    surfaceContainerLowest: AppColors.background,
    surfaceContainerLow: AppColors.card,
    surfaceContainer: AppColors.card,
    surfaceContainerHigh: AppColors.card,
    surfaceContainerHighest: AppColors.field,
    outline: AppColors.outline,
    outlineVariant: AppColors.rail,
    error: AppColors.danger,
    onError: AppColors.onDanger,
  );

  final textTheme =
      TextTheme(
        displayLarge: AppText.display,
        displayMedium: archivo(
          size: 44,
          weight: 800,
          width: AppFonts.condensed,
        ),
        displaySmall: archivo(size: 36, weight: 800, width: AppFonts.condensed),
        headlineLarge: archivo(size: 30, weight: 750),
        headlineMedium: archivo(size: 26, weight: 750),
        headlineSmall: archivo(size: 22, weight: 700),
        titleLarge: archivo(size: 20, weight: 700),
        titleMedium: archivo(size: 16, weight: 650),
        titleSmall: archivo(size: 14, weight: 650),
        bodyLarge: archivo(size: 16),
        bodyMedium: archivo(size: 14),
        bodySmall: archivo(size: 12),
        labelLarge: archivo(size: 15, weight: 700),
        labelMedium: archivo(size: 12, weight: 600),
        labelSmall: archivo(size: 11, weight: 600),
      ).apply(
        bodyColor: AppColors.textPrimary,
        displayColor: AppColors.textPrimary,
      );

  const roundedControl = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(AppRadii.control),
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: AppFonts.family,
    textTheme: textTheme,
    scaffoldBackgroundColor: AppColors.background,
    appBarTheme: AppBarTheme(
      backgroundColor: WidgetStateColor.resolveWith(
        (states) => states.contains(WidgetState.scrolledUnder)
            ? AppColors.card
            : AppColors.background,
      ),
      foregroundColor: AppColors.textPrimary,
      iconTheme: const IconThemeData(color: AppColors.textPrimary),
      actionsIconTheme: const IconThemeData(color: AppColors.textSecondary),
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      titleSpacing: 8,
      titleTextStyle: archivo(
        size: 20,
        weight: 700,
        color: AppColors.textPrimary,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.background,
      indicatorColor: AppColors.rail,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      height: 72,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => archivo(
          size: 12,
          weight: 600,
          color: states.contains(WidgetState.selected)
              ? AppColors.textPrimary
              : AppColors.textSecondary,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          color: states.contains(WidgetState.selected)
              ? AppColors.accent
              : AppColors.textSecondary,
        ),
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: AppColors.accent,
      foregroundColor: AppColors.onAccent,
      elevation: 0,
      focusElevation: 0,
      hoverElevation: 0,
      highlightElevation: 0,
      extendedTextStyle: AppText.button.copyWith(fontSize: 16),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(AppRadii.card),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.accent,
        foregroundColor: AppColors.onAccent,
        minimumSize: const Size(64, 48),
        textStyle: AppText.button,
        shape: roundedControl,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.textPrimary,
        minimumSize: const Size(64, 48),
        textStyle: AppText.button,
        side: const BorderSide(color: AppColors.rail, width: 1.5),
        shape: roundedControl,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.accent,
        minimumSize: const Size(48, 44),
        textStyle: AppText.button,
        shape: roundedControl,
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(minimumSize: const Size(48, 48)),
    ),
    cardTheme: const CardThemeData(
      color: AppColors.card,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(AppRadii.card),
      ),
    ),
    listTileTheme: ListTileThemeData(
      iconColor: AppColors.textSecondary,
      titleTextStyle: archivo(
        size: 16,
        weight: 600,
        color: AppColors.textPrimary,
      ),
      subtitleTextStyle: archivo(size: 13, color: AppColors.textSecondary),
      minVerticalPadding: 12,
    ),
    dividerTheme: const DividerThemeData(
      color: AppColors.rail,
      thickness: 1,
      space: 1,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.card,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(AppRadii.sheet),
      ),
      titleTextStyle: archivo(
        size: 22,
        weight: 700,
        color: AppColors.textPrimary,
      ),
      contentTextStyle: archivo(size: 15, color: AppColors.textSecondary),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.card,
      surfaceTintColor: Colors.transparent,
      dragHandleColor: AppColors.outline,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: AppRadii.sheet),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: AppColors.field,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(AppRadii.control),
      ),
      textStyle: archivo(size: 15, color: AppColors.textPrimary),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.textPrimary,
      contentTextStyle: archivo(
        size: 14,
        weight: 500,
        color: AppColors.background,
      ),
      actionTextColor: AppColors.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(AppRadii.control),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: AppColors.card,
      selectedColor: AppColors.accent,
      secondarySelectedColor: AppColors.accent,
      side: BorderSide.none,
      labelStyle: archivo(size: 14, weight: 600, color: AppColors.textPrimary),
      secondaryLabelStyle: archivo(
        size: 14,
        weight: 600,
        color: AppColors.onAccent,
      ),
      checkmarkColor: AppColors.onAccent,
      shape: const StadiumBorder(),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        backgroundColor: AppColors.card,
        selectedBackgroundColor: AppColors.accent,
        selectedForegroundColor: AppColors.onAccent,
        foregroundColor: AppColors.textPrimary,
        side: const BorderSide(color: AppColors.rail),
        textStyle: archivo(size: 14, weight: 600),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? AppColors.onAccent
            : AppColors.textSecondary,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? AppColors.accent
            : AppColors.field,
      ),
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? AppColors.done
            : Colors.transparent,
      ),
      checkColor: WidgetStateProperty.all(AppColors.onDone),
      side: const BorderSide(color: AppColors.outline, width: 2),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: AppColors.accent,
      linearTrackColor: AppColors.rail,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.field,
      hintStyle: archivo(color: AppColors.textSecondary),
      labelStyle: archivo(color: AppColors.textSecondary),
      floatingLabelStyle: WidgetStateTextStyle.resolveWith(
        (states) => archivo(
          color: states.contains(WidgetState.error)
              ? AppColors.danger
              : states.contains(WidgetState.focused)
              ? AppColors.accent
              : AppColors.textSecondary,
        ),
      ),
      border: const OutlineInputBorder(
        borderRadius: BorderRadius.all(AppRadii.field),
        borderSide: BorderSide.none,
      ),
      enabledBorder: const OutlineInputBorder(
        borderRadius: BorderRadius.all(AppRadii.field),
        borderSide: BorderSide.none,
      ),
      focusedBorder: const OutlineInputBorder(
        borderRadius: BorderRadius.all(AppRadii.field),
        borderSide: BorderSide(color: AppColors.accent, width: 2),
      ),
      errorBorder: const OutlineInputBorder(
        borderRadius: BorderRadius.all(AppRadii.field),
        borderSide: BorderSide(color: AppColors.danger, width: 2),
      ),
    ),
    textSelectionTheme: const TextSelectionThemeData(
      cursorColor: AppColors.accent,
      selectionHandleColor: AppColors.accent,
    ),
  );
}
