import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// The app's colors, picked from the inspiration images (login_1.png).
abstract final class AppColors {
  /// The accent: buttons, links, focus, spinner.
  static const blue = Color(0xFF1E7BFF);

  /// Main text.
  static const ink = Color(0xFF0F172A);

  /// Second text: subtitles, hints, icons in fields.
  static const gray = Color(0xFF64748B);

  /// Borders of fields and outlined buttons.
  static const border = Color(0xFFE2E8F0);

  /// The floating nav bar and the map page.
  static const navy = Color(0xFF0B1220);

  /// The pale blue background of Welcome, Login, Register and Splash:
  /// a gradient from top to bottom.
  static const paleTop = Color(0xFFE8F0FF);
  static const paleBottom = Color(0xFFF7F9FF);
}

/// Every field and button is a pill: a radius of half its height.
const _pill = BorderRadius.all(Radius.circular(28));

OutlineInputBorder _fieldBorder(Color color, {double width = 1}) =>
    OutlineInputBorder(
      borderRadius: _pill,
      borderSide: BorderSide(color: color, width: width),
    );

/// The light theme: Outfit everywhere, white pages, blue accent,
/// pill fields and buttons, red only for errors.
ThemeData buildAppTheme() {
  final colors =
      ColorScheme.fromSeed(
        seedColor: AppColors.blue,
        brightness: Brightness.light,
      ).copyWith(
        primary: AppColors.blue,
        onPrimary: Colors.white,
        surface: Colors.white,
        onSurface: AppColors.ink,
        onSurfaceVariant: AppColors.gray,
        outline: AppColors.border,
      );

  return ThemeData(
    useMaterial3: true,
    colorScheme: colors,
    fontFamily: 'Outfit', // the family name from pubspec.yaml
    scaffoldBackgroundColor: Colors.white,
    // Only the styles we change; the rest keep Flutter's defaults.
    textTheme: const TextTheme(
      headlineMedium: TextStyle(
        fontSize: 28,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.5,
      ),
      titleMedium: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
      bodyLarge: TextStyle(fontSize: 16),
      bodyMedium: TextStyle(fontSize: 15),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.white,
      foregroundColor: AppColors.ink,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: true,
      titleTextStyle: TextStyle(
        fontFamily: 'Outfit',
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: AppColors.ink,
      ),
    ),
    // The back arrow that AppBar adds by itself on a page opened on top
    // (Settings...): the same Phosphor caret as the round back button.
    actionIconTheme: ActionIconThemeData(
      backButtonIconBuilder: (_) =>
          const Icon(PhosphorIconsRegular.caretLeft, size: 22),
    ),
    // Dialogs (Delete account, About): white like the pages, not the
    // lavender tint Material makes from the seed color.
    dialogTheme: const DialogThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: TextStyle(
        fontFamily: 'Outfit',
        fontSize: 20,
        fontWeight: FontWeight.w600,
        color: AppColors.ink,
      ),
    ),
    // Tabs inside a page (Map | Trips | Drafts): dark text when open,
    // gray when not, and a blue line under the whole open tab.
    tabBarTheme: const TabBarThemeData(
      labelColor: AppColors.ink,
      unselectedLabelColor: AppColors.gray,
      indicatorColor: AppColors.blue,
      indicatorSize: TabBarIndicatorSize.tab,
      dividerColor: AppColors.border,
      labelPadding: EdgeInsets.symmetric(horizontal: 8),
      labelStyle: TextStyle(
        fontFamily: 'Outfit',
        fontSize: 15,
        fontWeight: FontWeight.w600,
      ),
      unselectedLabelStyle: TextStyle(
        fontFamily: 'Outfit',
        fontSize: 15,
        fontWeight: FontWeight.w500,
      ),
    ),
    // Pill fields: white inside, gray border, blue border while typing.
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      hintStyle: const TextStyle(color: AppColors.gray),
      // The icon at the start is blue while the field is focused.
      prefixIconColor: WidgetStateColor.resolveWith(
        (states) => states.contains(WidgetState.focused)
            ? AppColors.blue
            : AppColors.gray,
      ),
      suffixIconColor: AppColors.gray,
      border: _fieldBorder(AppColors.border),
      enabledBorder: _fieldBorder(AppColors.border),
      focusedBorder: _fieldBorder(AppColors.blue, width: 1.5),
      errorBorder: _fieldBorder(colors.error),
      focusedErrorBorder: _fieldBorder(colors.error, width: 1.5),
    ),
    // Full-width pill buttons, 52 high.
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        shape: const StadiumBorder(),
        textStyle: const TextStyle(
          fontFamily: 'Outfit',
          fontSize: 16,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        shape: const StadiumBorder(),
        foregroundColor: AppColors.ink,
        backgroundColor: Colors.white,
        side: const BorderSide(color: AppColors.border),
        textStyle: const TextStyle(
          fontFamily: 'Outfit',
          fontSize: 16,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.blue,
        textStyle: const TextStyle(
          fontFamily: 'Outfit',
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
  );
}
