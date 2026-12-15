import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import 'pocket_pod_tokens.dart';

/// Daylight (Light) and Smoked Charcoal (Dark) Material 3 theme builder
/// for PocketPod, faithfully matching the 2026 Google Stitch screens.
abstract final class AppTheme {
  static ThemeData get light => buildLight();
  static ThemeData get dark => buildDark();

  static ThemeData buildLight({bool? useGoogleFonts}) => _buildTheme(
        colors: PocketPodColors.light,
        useGoogleFonts: useGoogleFonts,
      );

  static ThemeData buildDark({bool? useGoogleFonts}) => _buildTheme(
        colors: PocketPodColors.dark,
        useGoogleFonts: useGoogleFonts,
      );

  /// Edge-to-edge transparent system bars matching Daylight or Smoked Charcoal.
  static SystemUiOverlayStyle systemOverlayStyleFor(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    return SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
      statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarDividerColor: Colors.transparent,
      systemNavigationBarIconBrightness:
          isDark ? Brightness.light : Brightness.dark,
      systemNavigationBarContrastEnforced: false,
    );
  }

  static bool get _shouldUseGoogleFonts {
    if (!GoogleFonts.config.allowRuntimeFetching) {
      return false;
    }
    try {
      final bindingType = WidgetsBinding.instance.runtimeType.toString();
      if (bindingType.contains('Test')) {
        return false;
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  static ThemeData _buildTheme({
    required PocketPodColors colors,
    bool? useGoogleFonts,
  }) {
    final isDark = colors.isDark;
    final enableGoogleFonts = useGoogleFonts ?? _shouldUseGoogleFonts;

    final colorScheme = ColorScheme(
      brightness: colors.brightness,
      primary: PocketPodPalette.brandBlueEnd,
      onPrimary: PocketPodPalette.pureWhite,
      primaryContainer: colors.navActivePillBg,
      onPrimaryContainer: colors.navActivePillIcon,
      secondary: PocketPodPalette.brandBlueStart,
      onSecondary: PocketPodPalette.pureWhite,
      secondaryContainer: colors.chipBg,
      onSecondaryContainer: colors.chipText,
      tertiary: PocketPodPalette.brandBlueLight,
      onTertiary: PocketPodPalette.pureWhite,
      error: colors.statusDanger,
      onError: PocketPodPalette.pureWhite,
      surface: colors.cardSurface,
      onSurface: colors.textPrimary,
      surfaceContainerLowest: colors.canvas,
      surfaceContainerLow: colors.canvas,
      surfaceContainer: colors.cardSurface,
      surfaceContainerHigh: colors.elevatedSurface,
      surfaceContainerHighest: colors.chipBg,
      onSurfaceVariant: colors.textSecondary,
      outline: colors.hairlineBorder,
      outlineVariant: colors.rowDivider,
      shadow: colors.cardShadowColor,
      scrim: const Color(0x80000000),
      inverseSurface:
          isDark ? PocketPodColors.light.cardSurface : PocketPodColors.dark.cardSurface,
      onInverseSurface:
          isDark ? PocketPodColors.light.textPrimary : PocketPodColors.dark.textPrimary,
      inversePrimary: PocketPodPalette.brandBlueLight,
    );

    final baseTextTheme = _buildBaseTextTheme(colors);
    final resolvedTextTheme = enableGoogleFonts
        ? _applyInterGoogleFonts(baseTextTheme)
        : baseTextTheme;

    return ThemeData(
      useMaterial3: true,
      brightness: colors.brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: colors.canvas,
      canvasColor: colors.canvas,
      fontFamily: PocketPodTypography.fontFamily,
      fontFamilyFallback: PocketPodTypography.fontFamilyFallback,
      textTheme: resolvedTextTheme,
      extensions: <ThemeExtension<dynamic>>[colors],
      splashFactory: InkSparkle.splashFactory,
      dividerColor: colors.rowDivider,
      dividerTheme: DividerThemeData(
        color: colors.rowDivider,
        thickness: 1,
        space: 1,
      ),
      iconTheme: IconThemeData(
        color: colors.textPrimary,
        size: 20,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: colors.textPrimary,
        systemOverlayStyle: systemOverlayStyleFor(colors.brightness),
        titleTextStyle: PocketPodTypography.displayTitle(
          color: colors.textPrimary,
        ),
      ),
      cardTheme: CardThemeData(
        color: colors.cardSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(PocketPodRadii.card),
          side: BorderSide(color: colors.hairlineBorder, width: 1),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colors.cardSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(PocketPodRadii.cardLg),
          side: BorderSide(color: colors.hairlineBorder, width: 1),
        ),
        titleTextStyle: PocketPodTypography.cardTitleLarge(
          color: colors.textPrimary,
          weight: FontWeight.w700,
        ),
        contentTextStyle: PocketPodTypography.bodyMedium(
          color: colors.textSecondary,
          weight: FontWeight.w400,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colors.cardSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        showDragHandle: true,
        dragHandleColor: colors.gestureBar,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(PocketPodRadii.artLg),
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark
            ? const Color(0xFF25272E)
            : const Color(0xFF111827),
        contentTextStyle: PocketPodTypography.inputBody(
          color: PocketPodPalette.pureWhite,
          weight: FontWeight.w500,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(PocketPodRadii.cardSm),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: colors.accentText,
          textStyle: PocketPodTypography.inputBody(weight: FontWeight.w600),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(PocketPodRadii.full),
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: PocketPodPalette.brandBlueEnd,
          foregroundColor: PocketPodPalette.pureWhite,
          textStyle: PocketPodTypography.inputBody(weight: FontWeight.w600),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(PocketPodRadii.full),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colors.searchBg,
        isDense: true,
        hintStyle: PocketPodTypography.inputBody(
          color: colors.textSecondary,
          weight: FontWeight.w500,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: PocketPodSpacing.space12,
          vertical: PocketPodSpacing.space8,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(PocketPodRadii.full),
          borderSide: BorderSide(color: colors.searchBorder, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(PocketPodRadii.full),
          borderSide: BorderSide(color: colors.searchBorder, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(PocketPodRadii.full),
          borderSide: BorderSide(color: colors.searchBorderFocused, width: 1.5),
        ),
      ),
    );
  }

  static TextTheme _buildBaseTextTheme(PocketPodColors colors) {
    return TextTheme(
      displayLarge: PocketPodTypography.displayTitle(color: colors.textPrimary),
      displayMedium: PocketPodTypography.displayTitle(color: colors.textPrimary),
      displaySmall: PocketPodTypography.detailTitle(color: colors.textPrimary),
      headlineLarge: PocketPodTypography.displayTitle(color: colors.textPrimary),
      headlineMedium: PocketPodTypography.detailTitle(color: colors.textPrimary),
      headlineSmall: PocketPodTypography.cardTitleLarge(
        color: colors.textPrimary,
        weight: FontWeight.w700,
      ),
      titleLarge: PocketPodTypography.detailTitle(color: colors.textPrimary),
      titleMedium: PocketPodTypography.cardTitleLarge(color: colors.textPrimary),
      titleSmall: PocketPodTypography.trackRowTitle(color: colors.textPrimary),
      bodyLarge: PocketPodTypography.trackRowTitle(
        color: colors.textPrimary,
        weight: FontWeight.w400,
      ),
      bodyMedium: PocketPodTypography.bodyMedium(
        color: colors.textPrimary,
        weight: FontWeight.w400,
      ),
      bodySmall: PocketPodTypography.captionMeta(color: colors.textSecondary),
      labelLarge: PocketPodTypography.bodyMedium(
        color: colors.textPrimary,
        weight: FontWeight.w600,
      ),
      labelMedium: PocketPodTypography.captionMeta(
        color: colors.textSecondary,
        weight: FontWeight.w600,
      ),
      labelSmall: PocketPodTypography.microLabel(
        color: colors.textMuted,
        weight: FontWeight.w600,
      ),
    );
  }

  static TextTheme _applyInterGoogleFonts(TextTheme base) {
    try {
      final inter = GoogleFonts.interTextTheme(base);
      return inter.apply(
        fontFamilyFallback: PocketPodTypography.fontFamilyFallback,
      );
    } catch (_) {
      return base;
    }
  }
}
