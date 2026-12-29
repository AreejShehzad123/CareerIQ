import 'package:animations/animations.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Design tokens for the "Aurora" dark theme — Linear/Vercel-inspired.
/// Deep navy canvas with electric purple + cyan gradient accents.
class AppColors {
  // Base canvas
  static const background = Color(0xFF07091A); // deep near-black navy
  static const backgroundAlt = Color(0xFF0B0F24); // slightly lifted
  static const surface = Color(0xFF0F1330); // card surface
  static const surfaceElevated = Color(0xFF151A3D); // elevated card
  static const surfaceGlass = Color(0x1AFFFFFF); // for glass cards (10% white)

  // Borders + dividers
  static const border = Color(0x1F8B93C4); // subtle cool border
  static const borderStrong = Color(0x339CA3D1);
  static const divider = Color(0x14FFFFFF);

  // Primary — electric violet
  static const primary = Color(0xFF8B5CF6); // vivid purple
  static const primaryBright = Color(0xFFA78BFA); // lighter hover
  static const primaryDeep = Color(0xFF6D28D9); // pressed state
  static const primaryTint = Color(0x338B5CF6);

  // Accent — electric cyan
  static const accent = Color(0xFF22D3EE); // cyan
  static const accentBright = Color(0xFF67E8F9);
  static const accentDeep = Color(0xFF0891B2);

  // Secondary — hot pink for highlights
  static const pink = Color(0xFFEC4899);
  static const pinkBright = Color(0xFFF472B6);

  // Text
  static const text = Color(0xFFF8FAFC); // primary (near-white)
  static const textBody = Color(0xFFCBD5E1); // body
  static const textMuted = Color(0xFF94A3B8); // secondary
  static const textSubtle = Color(0xFF7F8EA6); // tertiary / meta
  static const textDim = Color(0xFF6B7A92); // placeholder

  // Semantic
  static const success = Color(0xFF10B981);
  static const successTint = Color(0x3310B981);
  static const warning = Color(0xFFFBBF24);
  static const warningTint = Color(0x33FBBF24);
  static const danger = Color(0xFFF43F5E);
  static const dangerTint = Color(0x33F43F5E);

  // Legacy aliases — keep so older screens don't break while we migrate.
  static const primaryDark = primaryDeep;
  static const interviewDark = Color(0xFF0B0F24);
}

/// Shared gradient presets. Import from `core/theme/gradients.dart` for
/// non-theme code — kept here as well so this file is a single source of truth.
class AppGradients {
  /// Primary CTA: violet → pink → cyan (Vercel-esque aurora).
  static const aurora = LinearGradient(
    colors: [Color(0xFF8B5CF6), Color(0xFFEC4899), Color(0xFF22D3EE)],
    stops: [0.0, 0.55, 1.0],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// Hero / big headline gradient (violet → cyan).
  static const headline = LinearGradient(
    colors: [Color(0xFFA78BFA), Color(0xFF22D3EE)],
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
  );

  /// Button: solid purple → deep purple with bright edge.
  static const button = LinearGradient(
    colors: [Color(0xFFA78BFA), Color(0xFF7C3AED)],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );

  /// Soft card gradient overlay (used behind glass cards).
  static const cardGlow = LinearGradient(
    colors: [Color(0x338B5CF6), Color(0x1A22D3EE)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// Background "aurora" radial haze for landing/hero sections.
  static const RadialGradient heroHaze = RadialGradient(
    center: Alignment.topRight,
    radius: 1.2,
    colors: [Color(0x668B5CF6), Color(0x0022D3EE), Color(0x00000000)],
    stops: [0.0, 0.5, 1.0],
  );

  /// Danger gradient for destructive actions.
  static const danger = LinearGradient(
    colors: [Color(0xFFF43F5E), Color(0xFFE11D48)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}

ThemeData buildAppTheme() {
  final base = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      brightness: Brightness.dark,
    ).copyWith(
      primary: AppColors.primary,
      secondary: AppColors.accent,
      surface: AppColors.surface,
      onSurface: AppColors.text,
      error: AppColors.danger,
    ),
    scaffoldBackgroundColor: AppColors.background,
    canvasColor: AppColors.background,
  );

  final textTheme = GoogleFonts.plusJakartaSansTextTheme(base.textTheme).apply(
    bodyColor: AppColors.text,
    displayColor: AppColors.text,
  );

  return base.copyWith(
    textTheme: textTheme,
    dividerColor: AppColors.divider,
    pageTransitionsTheme: PageTransitionsTheme(
      builders: {
        for (final platform in TargetPlatform.values)
          platform: const SharedAxisPageTransitionsBuilder(
            transitionType: SharedAxisTransitionType.horizontal,
            fillColor: AppColors.background,
          ),
      },
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.background,
      foregroundColor: AppColors.text,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        color: AppColors.text,
        fontSize: 18,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
      ),
    ),
    cardTheme: CardThemeData(
      color: AppColors.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.border, width: 1),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(horizontal: 22),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: GoogleFonts.plusJakartaSans(
          fontWeight: FontWeight.w700,
          fontSize: 14.5,
          letterSpacing: 0.1,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.textBody,
        minimumSize: const Size(0, 48),
        side: const BorderSide(color: AppColors.borderStrong),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.primaryBright,
        textStyle: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w600),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surfaceElevated,
      hintStyle: const TextStyle(color: AppColors.textDim, fontSize: 14),
      labelStyle: const TextStyle(color: AppColors.textMuted),
      prefixIconColor: AppColors.textMuted,
      suffixIconColor: AppColors.textMuted,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.primaryBright, width: 1.6),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.danger, width: 1.4),
      ),
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return AppColors.primary;
        return Colors.transparent;
      }),
      side: const BorderSide(color: AppColors.borderStrong, width: 1.3),
      checkColor: WidgetStateProperty.all(Colors.white),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: AppColors.surfaceElevated,
      selectedColor: AppColors.primaryTint,
      labelStyle: const TextStyle(color: AppColors.text, fontWeight: FontWeight.w600),
      side: const BorderSide(color: AppColors.border),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColors.surfaceElevated,
      contentTextStyle: const TextStyle(color: AppColors.text),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      behavior: SnackBarBehavior.floating,
    ),
    dividerTheme: const DividerThemeData(
      color: AppColors.divider,
      thickness: 1,
      space: 1,
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: AppColors.primaryBright,
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.border),
      ),
      textStyle: const TextStyle(color: AppColors.text, fontSize: 12),
    ),
  );
}
