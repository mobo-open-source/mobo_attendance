import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

/// Extension to adjust color brightness using HSL color space.
///
/// Allows increasing or decreasing lightness of a color safely
/// while keeping hue and saturation unchanged.
extension ColorBrightness on Color {
  /// Returns a new color with adjusted brightness.
  ///
  /// [brightnessDelta] → Positive = lighter, Negative = darker
  /// Value is clamped between 0.0 and 1.0.
  Color withBrightness(double brightnessDelta) {
    final hsl = HSLColor.fromColor(this);

    final newLightness = (hsl.lightness + brightnessDelta).clamp(0.0, 1.0);
    return hsl.withLightness(newLightness).toColor();
  }
}

/// Centralized application theme configuration.
///
/// Contains:
/// • Primary & secondary brand colors
/// • Light theme configuration
/// • Dark theme configuration
/// • Common component theming (AppBar, Buttons, Inputs)
class AppTheme {
  /// Main brand color used across the app.
  static const Color primaryColor = Color(0xFFC03355);

  /// Secondary supporting color (usually backgrounds / contrast).
  static const Color secondaryColor = Color(0xFFffffff);

  /// Date picker styled like the Mobo Events calendar: brand header, white
  /// (dark: grey) surface, 28px corners.
  static DatePickerThemeData datePickerTheme(bool isDark) =>
      DatePickerThemeData(
        backgroundColor: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        surfaceTintColor: Colors.transparent,
        headerBackgroundColor: primaryColor,
        headerForegroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        dayForegroundColor: WidgetStateProperty.resolveWith(
          (st) => st.contains(WidgetState.selected)
              ? Colors.white
              : (isDark ? Colors.white : Colors.black87),
        ),
        todayForegroundColor: WidgetStateProperty.resolveWith(
          (st) =>
              st.contains(WidgetState.selected) ? Colors.white : primaryColor,
        ),
        todayBorder: const BorderSide(color: primaryColor),
        cancelButtonStyle: TextButton.styleFrom(foregroundColor: primaryColor),
        confirmButtonStyle: TextButton.styleFrom(foregroundColor: primaryColor),
      );

  /// Builder for date/time pickers: makes the text cursor and its handle
  /// white (they sit on the primary-coloured hour/minute field).
  static Widget pickerBuilder(BuildContext ctx, Widget? child) {
    final theme = Theme.of(ctx);
    return Theme(
      data: theme.copyWith(
        textSelectionTheme: theme.textSelectionTheme.copyWith(
          cursorColor: Colors.white,
          selectionHandleColor: Colors.white,
        ),
      ),
      child: child!,
    );
  }

  /// Picks a date range with two Mobo-Events-style calendar dialogs
  /// (start date, then end date) instead of the full-screen range picker.
  /// Returns null if either step is cancelled.
  static Future<DateTimeRange?> pickDateRange(
    BuildContext context, {
    DateTimeRange? initial,
    DateTime? firstDate,
    DateTime? lastDate,
  }) async {
    final first = firstDate ?? DateTime(1990);
    final last = lastDate ?? DateTime(2100);

    Widget themed(BuildContext ctx, Widget? child) {
      final isDark = Theme.of(ctx).brightness == Brightness.dark;
      return Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: Theme.of(ctx).colorScheme.copyWith(
            primary: primaryColor,
            onPrimary: Colors.white,
          ),
          datePickerTheme: datePickerTheme(isDark),
          textSelectionTheme: Theme.of(ctx).textSelectionTheme.copyWith(
            cursorColor: Colors.white,
            selectionHandleColor: Colors.white,
          ),
        ),
        child: child!,
      );
    }

    final start = await showDatePicker(
      context: context,
      helpText: 'Select start date',
      initialDate: initial?.start ?? DateTime.now(),
      firstDate: first,
      lastDate: last,
      builder: themed,
    );
    if (start == null || !context.mounted) return null;

    var endInitial = initial?.end ?? start;
    if (endInitial.isBefore(start)) endInitial = start;
    final end = await showDatePicker(
      context: context,
      helpText: 'Select end date',
      initialDate: endInitial,
      firstDate: start,
      lastDate: last,
      builder: themed,
    );
    if (end == null) return null;
    return DateTimeRange(start: start, end: end);
  }

  /// Time picker styled like the Mobo Events one.
  static TimePickerThemeData timePickerTheme(bool isDark) {
    final fill = isDark ? Colors.grey[800]! : Colors.grey[100]!;
    Color unselected() => isDark ? Colors.white70 : Colors.black87;
    return TimePickerThemeData(
      backgroundColor: isDark ? const Color(0xFF1E1E1E) : Colors.white,
      hourMinuteTextColor: WidgetStateColor.resolveWith(
        (st) => st.contains(WidgetState.selected) ? Colors.white : unselected(),
      ),
      hourMinuteColor: WidgetStateColor.resolveWith(
        (st) => st.contains(WidgetState.selected) ? primaryColor : fill,
      ),
      dialHandColor: primaryColor,
      dialBackgroundColor: primaryColor.withOpacity(0.1),
      dayPeriodColor: WidgetStateColor.resolveWith(
        (st) => st.contains(WidgetState.selected)
            ? primaryColor
            : Colors.transparent,
      ),
      dayPeriodTextColor: WidgetStateColor.resolveWith(
        (st) => st.contains(WidgetState.selected) ? Colors.white : unselected(),
      ),
      dayPeriodBorderSide: BorderSide(
        color: isDark ? Colors.grey[700]! : Colors.grey.shade300,
      ),
      cancelButtonStyle: TextButton.styleFrom(foregroundColor: primaryColor),
      confirmButtonStyle: TextButton.styleFrom(foregroundColor: primaryColor),
    );
  }

  /// Light mode theme configuration.
  ///
  /// Includes:
  /// • Manrope font
  /// • Seed-based color scheme
  /// • Light scaffold background
  /// • Styled AppBar, Buttons and Inputs
  static ThemeData lightTheme = ThemeData(
    datePickerTheme: datePickerTheme(false),
    timePickerTheme: timePickerTheme(false),
    brightness: Brightness.light,
    primaryColor: primaryColor,
    fontFamily: GoogleFonts.manrope().fontFamily,
    colorScheme: ColorScheme.fromSeed(
      seedColor: primaryColor,
      brightness: Brightness.light,
      primary: primaryColor,
      secondary: secondaryColor,
    ),
    scaffoldBackgroundColor: const Color(0xFFF5F7FA),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: primaryColor,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: primaryColor,
      foregroundColor: Colors.white,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: primaryColor, width: 2),
      ),
    ),
  );

  /// Dark mode theme configuration.
  ///
  /// Optimized for low-light UI with:
  /// • Dark scaffold background
  /// • Same brand color identity
  /// • Consistent component styling
  static ThemeData darkTheme = ThemeData(
    datePickerTheme: datePickerTheme(true),
    timePickerTheme: timePickerTheme(true),
    brightness: Brightness.dark,
    primaryColor: primaryColor,
    fontFamily: GoogleFonts.manrope().fontFamily,
    colorScheme: ColorScheme.fromSeed(
      seedColor: primaryColor,
      brightness: Brightness.dark,
      primary: primaryColor,
      secondary: secondaryColor,
    ),
    scaffoldBackgroundColor: const Color(0xFF181A20),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: primaryColor,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: primaryColor,
      foregroundColor: Colors.white,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: primaryColor, width: 2),
      ),
    ),
  );
}
