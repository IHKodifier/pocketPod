import 'package:flutter/material.dart';

/// Theme-invariant PocketPod brand, highlight, and overlay colors.
abstract final class PocketPodPalette {
  static const Color brandBlueStart = Color(0xFF058CF5);
  static const Color brandBlueEnd = Color(0xFF015DE6);
  static const Color brandBlueDeep = Color(0xFF003FA3);
  static const Color brandBlueLight = Color(0xFF60A5FA);
  static const Color brandBlueSoft = Color(0xFF93C5FD);

  static const Color pureWhite = Color(0xFFFFFFFF);
  static const Color whiteSubtle = Color(0xD9FFFFFF); // 85%
  static const Color whiteBright = Color(0xF2FFFFFF); // 95%
  static const Color whiteGlass20 = Color(0x33FFFFFF); // 20%
  static const Color whiteGlass24 = Color(0x3DFFFFFF); // 24%
  static const Color whiteGlass30 = Color(0x4DFFFFFF); // 30%
  static const Color whiteGlass35 = Color(0x59FFFFFF); // 35%
  static const Color badgeOverlayDark = Color(0x8C000000); // 55%

  static const Color thumbStart = Color(0xFFFFFFFF);
  static const Color thumbMid = Color(0xFFE2E8F0);
  static const Color thumbEnd = Color(0xFFCBD5E1);
}

/// Signature Apple Blue 2026 selection & CTA gradient (135 deg).
const LinearGradient kPocketPodBlueGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [
    PocketPodPalette.brandBlueStart,
    PocketPodPalette.brandBlueEnd,
  ],
);

/// Horizontal progress scrubber & volume active fill gradient (90 deg).
const LinearGradient kPocketPodScrubberGradient = LinearGradient(
  begin: Alignment.centerLeft,
  end: Alignment.centerRight,
  colors: [
    PocketPodPalette.brandBlueStart,
    PocketPodPalette.brandBlueEnd,
  ],
);

/// Vertical 5-band EQ fader fill gradient (180 deg).
const LinearGradient kPocketPodEqFaderGradient = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [
    PocketPodPalette.brandBlueStart,
    PocketPodPalette.brandBlueEnd,
  ],
);

/// Translucent vertical area fill underneath the 5-band EQ curve.
const LinearGradient kPocketPodEqAreaGradient = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [
    Color(0x38058CF5), // rgba(5, 140, 245, 0.22)
    Color(0x05015DE6), // rgba(1, 93, 230, 0.02)
  ],
);

/// Tactile chrome scrubber / volume / EQ thumb gradient.
const RadialGradient kPocketPodThumbGradient = RadialGradient(
  center: Alignment(-0.3, -0.4),
  radius: 0.9,
  colors: [
    PocketPodPalette.thumbStart,
    PocketPodPalette.thumbMid,
    PocketPodPalette.thumbEnd,
  ],
  stops: [0.0, 0.65, 1.0],
);

/// Cohesive metallic-blue and smoked-charcoal swatches for avatars, icon tiles,
/// and deterministic fallback album covers.
abstract final class PocketPodSwatches {
  static const LinearGradient appleBlue = kPocketPodBlueGradient;

  static const LinearGradient steelBlue = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF6D84A2), Color(0xFF2D4463)],
  );

  static const LinearGradient deepSlate = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF4D6687), Color(0xFF1A293D)],
  );

  static const LinearGradient smokedCharcoal = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF3A3A3A), Color(0xFF111111)],
  );

  static const LinearGradient zincGraphite = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF52525B), Color(0xFF18181B)],
  );

  static const LinearGradient deepCobalt = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF058CF5), Color(0xFF003FA3)],
  );

  static const LinearGradient discoveryMidnight = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    stops: [0.0, 0.48, 1.0],
    colors: [
      Color(0xFF0B132B),
      Color(0xFF1C2541),
      Color(0xFF058CF5),
    ],
  );

  /// The 6 primary Stitch artist/playlist avatar gradient swatches.
  static const List<LinearGradient> primary = [
    appleBlue,
    steelBlue,
    deepSlate,
    smokedCharcoal,
    zincGraphite,
    deepCobalt,
  ];

  /// Deterministically picks one of the 6 primary swatches for a given string.
  static LinearGradient forKey(String key) {
    final normalized = key.trim().toLowerCase();
    if (normalized.isEmpty) return steelBlue;
    var hash = 0;
    for (final codeUnit in normalized.codeUnits) {
      hash = ((hash * 31) + codeUnit) & 0x7FFFFFFF;
    }
    return primary[hash % primary.length];
  }
}

/// Spacing constants aligned to the Stitch 390x844 reference frame.
abstract final class PocketPodSpacing {
  static const double space2 = 2;
  static const double space4 = 4;
  static const double space6 = 6;
  static const double space8 = 8;
  static const double space10 = 10;
  static const double space12 = 12;
  static const double space14 = 14;
  static const double space16 = 16;
  static const double space20 = 20;
  static const double space26 = 26;
}

/// Border radii aligned to DESIGN_SYSTEM.md §4.2.
abstract final class PocketPodRadii {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 10;
  static const double lg = 12;
  static const double cardSm = 14;
  static const double cardMd = 15;
  static const double card = 16;
  static const double cardLg = 18;
  static const double artLg = 20;
  static const double full = 9999;
}

/// Motion timings & curves aligned to DESIGN_SYSTEM.md §4.4.
abstract final class PocketPodMotion {
  static const Duration themeCrossfade = Duration(milliseconds: 220);
  static const Duration chipPress = Duration(milliseconds: 120);
  static const Duration switchToggle = Duration(milliseconds: 180);
  static const Duration rowSelection = Duration(milliseconds: 150);

  static const Curve standardCurve = Curves.easeInOut;
  static const Curve pressCurve = Curves.easeOut;
}

/// Elevation & glow shadow presets aligned to DESIGN_SYSTEM.md §4.3.
abstract final class PocketPodShadows {
  static const List<BoxShadow> appleBluePill = [
    BoxShadow(
      color: Color(0x6B015DE6),
      blurRadius: 16,
      spreadRadius: -4,
      offset: Offset(0, 6),
    ),
  ];

  static const List<BoxShadow> selectedRow = [
    BoxShadow(
      color: Color(0x73015DE6),
      blurRadius: 20,
      spreadRadius: -6,
      offset: Offset(0, 8),
    ),
  ];

  static const List<BoxShadow> selectedAlbum = [
    BoxShadow(
      color: Color(0x7A015DE6),
      blurRadius: 22,
      spreadRadius: -6,
      offset: Offset(0, 10),
    ),
  ];

  static const List<BoxShadow> heroPlayButton = [
    BoxShadow(
      color: Color(0x80015DE6),
      blurRadius: 24,
      spreadRadius: -4,
      offset: Offset(0, 10),
    ),
  ];

  static const List<BoxShadow> switchKnob = [
    BoxShadow(
      color: Color(0x47000000),
      blurRadius: 4,
      offset: Offset(0, 1),
    ),
  ];

  static const List<BoxShadow> scrubberThumb = [
    BoxShadow(
      color: Color(0x73000000),
      blurRadius: 6,
      offset: Offset(0, 2),
    ),
  ];
}

/// Complete semantic color palette for Daylight (Light) and Smoked Charcoal (Dark).
@immutable
class PocketPodColors extends ThemeExtension<PocketPodColors> {
  const PocketPodColors({
    required this.brightness,
    required this.canvas,
    required this.canvasImmersive,
    required this.meshPrimary,
    required this.meshSecondary,
    required this.meshImmersivePrimary,
    required this.meshImmersiveSecondary,
    required this.topBarBg,
    required this.topBarImmersiveBg,
    required this.topBarBorder,
    required this.cardSurface,
    required this.elevatedSurface,
    required this.hairlineBorder,
    required this.rowDivider,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.chipBg,
    required this.chipBgImmersive,
    required this.chipText,
    required this.themeDotColor,
    required this.badgeBg,
    required this.badgeText,
    required this.sdBadgeBg,
    required this.sdBadgeText,
    required this.toggleOff,
    required this.sliderTrackBg,
    required this.transportBtnBg,
    required this.transportBtnHover,
    required this.eqGridLine,
    required this.searchBg,
    required this.searchBorder,
    required this.searchBorderFocused,
    required this.azRailBg,
    required this.azRailText,
    required this.miniPlayerBg,
    required this.bottomDockBg,
    required this.navBg,
    required this.navBorder,
    required this.navActivePillBg,
    required this.navActivePillIcon,
    required this.gestureBar,
    required this.brandBlueStart,
    required this.brandBlueEnd,
    required this.accentText,
    required this.cardShadowColor,
    required this.artShadowColor,
    required this.miniPlayerShadowColor,
    required this.statusSuccess,
    required this.statusWarning,
    required this.statusDanger,
  });

  /// Canonical Daylight (Light Mode) tokens from DESIGN_SYSTEM.md.
  static const PocketPodColors light = PocketPodColors(
    brightness: Brightness.light,
    canvas: Color(0xFFF4F6FA),
    canvasImmersive: Color(0xFFF4F6FA),
    meshPrimary: Color(0x1C058CF5),
    meshSecondary: Color(0x246D84A2),
    meshImmersivePrimary: Color(0x24058CF5),
    meshImmersiveSecondary: Color(0x2E6D84A2),
    topBarBg: Color(0xE0F4F6FA),
    topBarImmersiveBg: Color(0xE0F4F6FA),
    topBarBorder: Color(0x1A2D4463),
    cardSurface: Color(0xFFFFFFFF),
    elevatedSurface: Color(0xFFF8FAFC),
    hairlineBorder: Color(0x142D4463),
    rowDivider: Color(0x122D4463),
    textPrimary: Color(0xFF111827),
    textSecondary: Color(0xFF526075),
    textMuted: Color(0xFF475569),
    chipBg: Color(0xFFE5ECF6),
    chipBgImmersive: Color(0xFFE5ECF6),
    chipText: Color(0xFF1E3A5F),
    themeDotColor: Color(0xFF3A3A3A),
    badgeBg: Color(0xFFEFF6FF),
    badgeText: Color(0xFF015DE6),
    sdBadgeBg: Color(0xFFF1F5F9),
    sdBadgeText: Color(0xFF334155),
    toggleOff: Color(0xFFCBD5E1),
    sliderTrackBg: Color(0x262D4463),
    transportBtnBg: Color(0x142D4463),
    transportBtnHover: Color(0x242D4463),
    eqGridLine: Color(0x172D4463),
    searchBg: Color(0xEBFFFFFF),
    searchBorder: Color(0x1F2D4463),
    searchBorderFocused: Color(0x59058CF5),
    azRailBg: Color(0xC7FFFFFF),
    azRailText: Color(0xFF475569),
    miniPlayerBg: Color(0xF0FFFFFF),
    bottomDockBg: Color(0xF0FFFFFF),
    navBg: Color(0xFFFFFFFF),
    navBorder: Color(0x1A2D4463),
    navActivePillBg: Color(0xFFDBEAFE),
    navActivePillIcon: Color(0xFF015DE6),
    gestureBar: Color(0x4D111827),
    brandBlueStart: PocketPodPalette.brandBlueStart,
    brandBlueEnd: PocketPodPalette.brandBlueEnd,
    accentText: Color(0xFF015DE6),
    cardShadowColor: Color(0x0A0F172A),
    artShadowColor: Color(0x470F172A),
    miniPlayerShadowColor: Color(0x29000000),
    statusSuccess: Color(0xFF16A34A),
    statusWarning: Color(0xFFD97706),
    statusDanger: Color(0xFFDC2626),
  );

  /// Canonical Smoked Charcoal (Dark Mode) tokens from DESIGN_SYSTEM.md.
  static const PocketPodColors dark = PocketPodColors(
    brightness: Brightness.dark,
    canvas: Color(0xFF111111),
    canvasImmersive: Color(0xFF0E0F13),
    meshPrimary: Color(0x29058CF5),
    meshSecondary: Color(0x4D3A3A3A),
    meshImmersivePrimary: Color(0x38058CF5),
    meshImmersiveSecondary: Color(0x593A3A3A),
    topBarBg: Color(0xE616171B),
    topBarImmersiveBg: Color(0xE0121318),
    topBarBorder: Color(0x14FFFFFF),
    cardSurface: Color(0xFF1C1D22),
    elevatedSurface: Color(0xFF25272E),
    hairlineBorder: Color(0x12FFFFFF),
    rowDivider: Color(0x0FFFFFFF),
    textPrimary: Color(0xFFF8FAFC),
    textSecondary: Color(0xFF94A3B8),
    textMuted: Color(0xFF94A3B8),
    chipBg: Color(0xFF2A2C34),
    chipBgImmersive: Color(0x1AFFFFFF),
    chipText: Color(0xFFE2E8F0),
    themeDotColor: Color(0xFFF8FAFC),
    badgeBg: Color(0x33058CF5),
    badgeText: Color(0xFF60A5FA),
    sdBadgeBg: Color(0xFF2A2C34),
    sdBadgeText: Color(0xFFCBD5E1),
    toggleOff: Color(0xFF3F424E),
    sliderTrackBg: Color(0x29FFFFFF),
    transportBtnBg: Color(0x17FFFFFF),
    transportBtnHover: Color(0x29FFFFFF),
    eqGridLine: Color(0x14FFFFFF),
    searchBg: Color(0xEB1E2026),
    searchBorder: Color(0x1AFFFFFF),
    searchBorderFocused: Color(0x73058CF5),
    azRailBg: Color(0xCC1C1D22),
    azRailText: Color(0xFF94A3B8),
    miniPlayerBg: Color(0xF01E2026),
    bottomDockBg: Color(0xF018191F),
    navBg: Color(0xFF18191E),
    navBorder: Color(0x14FFFFFF),
    navActivePillBg: Color(0x38058CF5),
    navActivePillIcon: Color(0xFF60A5FA),
    gestureBar: Color(0x57FFFFFF),
    brandBlueStart: PocketPodPalette.brandBlueStart,
    brandBlueEnd: PocketPodPalette.brandBlueEnd,
    accentText: Color(0xFF60A5FA),
    cardShadowColor: Color(0x1A000000),
    artShadowColor: Color(0xBF000000),
    miniPlayerShadowColor: Color(0x52000000),
    statusSuccess: Color(0xFF4ADE80),
    statusWarning: Color(0xFFFBBF24),
    statusDanger: Color(0xFFF87171),
  );

  final Brightness brightness;

  // Canvas & ambient lighting
  final Color canvas;
  final Color canvasImmersive;
  final Color meshPrimary;
  final Color meshSecondary;
  final Color meshImmersivePrimary;
  final Color meshImmersiveSecondary;

  // Top chrome
  final Color topBarBg;
  final Color topBarImmersiveBg;
  final Color topBarBorder;

  // Surfaces & borders
  final Color cardSurface;
  final Color elevatedSurface;
  final Color hairlineBorder;
  final Color rowDivider;

  // Typography
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;

  // Chips, badges & controls
  final Color chipBg;
  final Color chipBgImmersive;
  final Color chipText;
  final Color themeDotColor;
  final Color badgeBg;
  final Color badgeText;
  final Color sdBadgeBg;
  final Color sdBadgeText;
  final Color toggleOff;

  // Sliders, transport & EQ
  final Color sliderTrackBg;
  final Color transportBtnBg;
  final Color transportBtnHover;
  final Color eqGridLine;

  // Search & A-Z rail
  final Color searchBg;
  final Color searchBorder;
  final Color searchBorderFocused;
  final Color azRailBg;
  final Color azRailText;

  // Mini-player & navigation
  final Color miniPlayerBg;
  final Color bottomDockBg;
  final Color navBg;
  final Color navBorder;
  final Color navActivePillBg;
  final Color navActivePillIcon;
  final Color gestureBar;

  // Brand & status
  final Color brandBlueStart;
  final Color brandBlueEnd;
  final Color accentText;
  final Color cardShadowColor;
  final Color artShadowColor;
  final Color miniPlayerShadowColor;
  final Color statusSuccess;
  final Color statusWarning;
  final Color statusDanger;

  bool get isDark => brightness == Brightness.dark;

  // Convenience aliases matching DESIGN_SYSTEM.md token table names
  Color get bgCanvas => canvas;
  Color get bgCanvasImmersive => canvasImmersive;
  Color get bgMeshPrimary => meshPrimary;
  Color get bgMeshSecondary => meshSecondary;
  Color get cardBg => cardSurface;
  Color get cardHover => elevatedSurface;
  Color get cardBorder => hairlineBorder;
  Color get sectionLabel => textMuted;
  Color get navPillBg => navActivePillBg;
  Color get navPillText => navActivePillIcon;

  LinearGradient get appleBlueGradient => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [brandBlueStart, brandBlueEnd],
      );

  List<LinearGradient> get avatarSwatches => PocketPodSwatches.primary;

  List<BoxShadow> get cardShadow => [
        BoxShadow(
          color: cardShadowColor,
          blurRadius: 8,
          offset: const Offset(0, 2),
        ),
      ];

  List<BoxShadow> get miniPlayerShadow => [
        BoxShadow(
          color: miniPlayerShadowColor,
          blurRadius: 24,
          spreadRadius: -6,
          offset: const Offset(0, 8),
        ),
      ];

  List<BoxShadow> get heroArtworkShadow => [
        BoxShadow(
          color: artShadowColor,
          blurRadius: isDark ? 48 : 42,
          spreadRadius: -12,
          offset: Offset(0, isDark ? 24 : 22),
        ),
      ];

  @override
  PocketPodColors copyWith({
    Brightness? brightness,
    Color? canvas,
    Color? canvasImmersive,
    Color? meshPrimary,
    Color? meshSecondary,
    Color? meshImmersivePrimary,
    Color? meshImmersiveSecondary,
    Color? topBarBg,
    Color? topBarImmersiveBg,
    Color? topBarBorder,
    Color? cardSurface,
    Color? elevatedSurface,
    Color? hairlineBorder,
    Color? rowDivider,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? chipBg,
    Color? chipBgImmersive,
    Color? chipText,
    Color? themeDotColor,
    Color? badgeBg,
    Color? badgeText,
    Color? sdBadgeBg,
    Color? sdBadgeText,
    Color? toggleOff,
    Color? sliderTrackBg,
    Color? transportBtnBg,
    Color? transportBtnHover,
    Color? eqGridLine,
    Color? searchBg,
    Color? searchBorder,
    Color? searchBorderFocused,
    Color? azRailBg,
    Color? azRailText,
    Color? miniPlayerBg,
    Color? bottomDockBg,
    Color? navBg,
    Color? navBorder,
    Color? navActivePillBg,
    Color? navActivePillIcon,
    Color? gestureBar,
    Color? brandBlueStart,
    Color? brandBlueEnd,
    Color? accentText,
    Color? cardShadowColor,
    Color? artShadowColor,
    Color? miniPlayerShadowColor,
    Color? statusSuccess,
    Color? statusWarning,
    Color? statusDanger,
  }) {
    return PocketPodColors(
      brightness: brightness ?? this.brightness,
      canvas: canvas ?? this.canvas,
      canvasImmersive: canvasImmersive ?? this.canvasImmersive,
      meshPrimary: meshPrimary ?? this.meshPrimary,
      meshSecondary: meshSecondary ?? this.meshSecondary,
      meshImmersivePrimary: meshImmersivePrimary ?? this.meshImmersivePrimary,
      meshImmersiveSecondary:
          meshImmersiveSecondary ?? this.meshImmersiveSecondary,
      topBarBg: topBarBg ?? this.topBarBg,
      topBarImmersiveBg: topBarImmersiveBg ?? this.topBarImmersiveBg,
      topBarBorder: topBarBorder ?? this.topBarBorder,
      cardSurface: cardSurface ?? this.cardSurface,
      elevatedSurface: elevatedSurface ?? this.elevatedSurface,
      hairlineBorder: hairlineBorder ?? this.hairlineBorder,
      rowDivider: rowDivider ?? this.rowDivider,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      chipBg: chipBg ?? this.chipBg,
      chipBgImmersive: chipBgImmersive ?? this.chipBgImmersive,
      chipText: chipText ?? this.chipText,
      themeDotColor: themeDotColor ?? this.themeDotColor,
      badgeBg: badgeBg ?? this.badgeBg,
      badgeText: badgeText ?? this.badgeText,
      sdBadgeBg: sdBadgeBg ?? this.sdBadgeBg,
      sdBadgeText: sdBadgeText ?? this.sdBadgeText,
      toggleOff: toggleOff ?? this.toggleOff,
      sliderTrackBg: sliderTrackBg ?? this.sliderTrackBg,
      transportBtnBg: transportBtnBg ?? this.transportBtnBg,
      transportBtnHover: transportBtnHover ?? this.transportBtnHover,
      eqGridLine: eqGridLine ?? this.eqGridLine,
      searchBg: searchBg ?? this.searchBg,
      searchBorder: searchBorder ?? this.searchBorder,
      searchBorderFocused: searchBorderFocused ?? this.searchBorderFocused,
      azRailBg: azRailBg ?? this.azRailBg,
      azRailText: azRailText ?? this.azRailText,
      miniPlayerBg: miniPlayerBg ?? this.miniPlayerBg,
      bottomDockBg: bottomDockBg ?? this.bottomDockBg,
      navBg: navBg ?? this.navBg,
      navBorder: navBorder ?? this.navBorder,
      navActivePillBg: navActivePillBg ?? this.navActivePillBg,
      navActivePillIcon: navActivePillIcon ?? this.navActivePillIcon,
      gestureBar: gestureBar ?? this.gestureBar,
      brandBlueStart: brandBlueStart ?? this.brandBlueStart,
      brandBlueEnd: brandBlueEnd ?? this.brandBlueEnd,
      accentText: accentText ?? this.accentText,
      cardShadowColor: cardShadowColor ?? this.cardShadowColor,
      artShadowColor: artShadowColor ?? this.artShadowColor,
      miniPlayerShadowColor:
          miniPlayerShadowColor ?? this.miniPlayerShadowColor,
      statusSuccess: statusSuccess ?? this.statusSuccess,
      statusWarning: statusWarning ?? this.statusWarning,
      statusDanger: statusDanger ?? this.statusDanger,
    );
  }

  @override
  PocketPodColors lerp(covariant ThemeExtension<PocketPodColors>? other, double t) {
    if (other is! PocketPodColors) return this;
    return PocketPodColors(
      brightness: t < 0.5 ? brightness : other.brightness,
      canvas: Color.lerp(canvas, other.canvas, t)!,
      canvasImmersive: Color.lerp(canvasImmersive, other.canvasImmersive, t)!,
      meshPrimary: Color.lerp(meshPrimary, other.meshPrimary, t)!,
      meshSecondary: Color.lerp(meshSecondary, other.meshSecondary, t)!,
      meshImmersivePrimary:
          Color.lerp(meshImmersivePrimary, other.meshImmersivePrimary, t)!,
      meshImmersiveSecondary:
          Color.lerp(meshImmersiveSecondary, other.meshImmersiveSecondary, t)!,
      topBarBg: Color.lerp(topBarBg, other.topBarBg, t)!,
      topBarImmersiveBg:
          Color.lerp(topBarImmersiveBg, other.topBarImmersiveBg, t)!,
      topBarBorder: Color.lerp(topBarBorder, other.topBarBorder, t)!,
      cardSurface: Color.lerp(cardSurface, other.cardSurface, t)!,
      elevatedSurface: Color.lerp(elevatedSurface, other.elevatedSurface, t)!,
      hairlineBorder: Color.lerp(hairlineBorder, other.hairlineBorder, t)!,
      rowDivider: Color.lerp(rowDivider, other.rowDivider, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      chipBg: Color.lerp(chipBg, other.chipBg, t)!,
      chipBgImmersive: Color.lerp(chipBgImmersive, other.chipBgImmersive, t)!,
      chipText: Color.lerp(chipText, other.chipText, t)!,
      themeDotColor: Color.lerp(themeDotColor, other.themeDotColor, t)!,
      badgeBg: Color.lerp(badgeBg, other.badgeBg, t)!,
      badgeText: Color.lerp(badgeText, other.badgeText, t)!,
      sdBadgeBg: Color.lerp(sdBadgeBg, other.sdBadgeBg, t)!,
      sdBadgeText: Color.lerp(sdBadgeText, other.sdBadgeText, t)!,
      toggleOff: Color.lerp(toggleOff, other.toggleOff, t)!,
      sliderTrackBg: Color.lerp(sliderTrackBg, other.sliderTrackBg, t)!,
      transportBtnBg: Color.lerp(transportBtnBg, other.transportBtnBg, t)!,
      transportBtnHover:
          Color.lerp(transportBtnHover, other.transportBtnHover, t)!,
      eqGridLine: Color.lerp(eqGridLine, other.eqGridLine, t)!,
      searchBg: Color.lerp(searchBg, other.searchBg, t)!,
      searchBorder: Color.lerp(searchBorder, other.searchBorder, t)!,
      searchBorderFocused:
          Color.lerp(searchBorderFocused, other.searchBorderFocused, t)!,
      azRailBg: Color.lerp(azRailBg, other.azRailBg, t)!,
      azRailText: Color.lerp(azRailText, other.azRailText, t)!,
      miniPlayerBg: Color.lerp(miniPlayerBg, other.miniPlayerBg, t)!,
      bottomDockBg: Color.lerp(bottomDockBg, other.bottomDockBg, t)!,
      navBg: Color.lerp(navBg, other.navBg, t)!,
      navBorder: Color.lerp(navBorder, other.navBorder, t)!,
      navActivePillBg: Color.lerp(navActivePillBg, other.navActivePillBg, t)!,
      navActivePillIcon:
          Color.lerp(navActivePillIcon, other.navActivePillIcon, t)!,
      gestureBar: Color.lerp(gestureBar, other.gestureBar, t)!,
      brandBlueStart: Color.lerp(brandBlueStart, other.brandBlueStart, t)!,
      brandBlueEnd: Color.lerp(brandBlueEnd, other.brandBlueEnd, t)!,
      accentText: Color.lerp(accentText, other.accentText, t)!,
      cardShadowColor: Color.lerp(cardShadowColor, other.cardShadowColor, t)!,
      artShadowColor: Color.lerp(artShadowColor, other.artShadowColor, t)!,
      miniPlayerShadowColor:
          Color.lerp(miniPlayerShadowColor, other.miniPlayerShadowColor, t)!,
      statusSuccess: Color.lerp(statusSuccess, other.statusSuccess, t)!,
      statusWarning: Color.lerp(statusWarning, other.statusWarning, t)!,
      statusDanger: Color.lerp(statusDanger, other.statusDanger, t)!,
    );
  }
}

/// Exact PocketPod typography roles from DESIGN_SYSTEM.md §3.
abstract final class PocketPodTypography {
  static const String fontFamily = 'Inter';
  static const List<String> fontFamilyFallback = [
    'Roboto',
    'SF Pro Text',
    'sans-serif',
  ];

  static const List<FontFeature> tabularFeatures = [
    FontFeature.tabularFigures(),
  ];

  static TextStyle displayTitle({Color? color}) => TextStyle(
        fontFamily: fontFamily,
        fontFamilyFallback: fontFamilyFallback,
        fontSize: 26,
        fontWeight: FontWeight.w700,
        height: 30 / 26,
        letterSpacing: -0.5,
        color: color,
      );

  static TextStyle detailTitle({Color? color}) => TextStyle(
        fontFamily: fontFamily,
        fontFamilyFallback: fontFamilyFallback,
        fontSize: 22,
        fontWeight: FontWeight.w700,
        height: 26 / 22,
        letterSpacing: -0.4,
        color: color,
      );

  static TextStyle cardTitleLarge({
    Color? color,
    FontWeight weight = FontWeight.w600,
    bool tabular = false,
  }) =>
      TextStyle(
        fontFamily: fontFamily,
        fontFamilyFallback: fontFamilyFallback,
        fontSize: 16,
        fontWeight: weight,
        height: 20 / 16,
        letterSpacing: -0.1,
        fontFeatures: tabular ? tabularFeatures : null,
        color: color,
      );

  static TextStyle trackRowTitle({
    Color? color,
    FontWeight weight = FontWeight.w600,
  }) =>
      TextStyle(
        fontFamily: fontFamily,
        fontFamilyFallback: fontFamilyFallback,
        fontSize: 15,
        fontWeight: weight,
        height: 19 / 15,
        letterSpacing: 0,
        color: color,
      );

  static TextStyle bodyMedium({
    Color? color,
    FontWeight weight = FontWeight.w600,
    bool tabular = false,
  }) =>
      TextStyle(
        fontFamily: fontFamily,
        fontFamilyFallback: fontFamilyFallback,
        fontSize: 14,
        fontWeight: weight,
        height: 18 / 14,
        letterSpacing: 0,
        fontFeatures: tabular ? tabularFeatures : null,
        color: color,
      );

  static TextStyle resultRowTitle({Color? color}) => TextStyle(
        fontFamily: fontFamily,
        fontFamilyFallback: fontFamilyFallback,
        fontSize: 13.5,
        fontWeight: FontWeight.w600,
        height: 17 / 13.5,
        letterSpacing: 0,
        color: color,
      );

  static TextStyle inputBody({
    Color? color,
    FontWeight weight = FontWeight.w500,
    bool tabular = false,
  }) =>
      TextStyle(
        fontFamily: fontFamily,
        fontFamilyFallback: fontFamilyFallback,
        fontSize: 13,
        fontWeight: weight,
        height: 17 / 13,
        letterSpacing: 0,
        fontFeatures: tabular ? tabularFeatures : null,
        color: color,
      );

  static TextStyle captionMeta({
    Color? color,
    FontWeight weight = FontWeight.w400,
    double letterSpacing = 0,
    bool tabular = false,
  }) =>
      TextStyle(
        fontFamily: fontFamily,
        fontFamilyFallback: fontFamilyFallback,
        fontSize: 12,
        fontWeight: weight,
        height: 16 / 12,
        letterSpacing: letterSpacing,
        fontFeatures: tabular ? tabularFeatures : null,
        color: color,
      );

  static TextStyle subCaption({Color? color}) => TextStyle(
        fontFamily: fontFamily,
        fontFamilyFallback: fontFamilyFallback,
        fontSize: 11.5,
        fontWeight: FontWeight.w400,
        height: 15 / 11.5,
        letterSpacing: 0,
        color: color,
      );

  static TextStyle microLabel({
    Color? color,
    FontWeight weight = FontWeight.w500,
    double letterSpacing = 0,
    bool tabular = false,
  }) =>
      TextStyle(
        fontFamily: fontFamily,
        fontFamilyFallback: fontFamilyFallback,
        fontSize: 11,
        fontWeight: weight,
        height: 14 / 11,
        letterSpacing: letterSpacing,
        fontFeatures: tabular ? tabularFeatures : null,
        color: color,
      );

  static TextStyle sectionEyebrow({Color? color}) => microLabel(
        color: color,
        weight: FontWeight.w700,
        letterSpacing: 0.6,
      );

  static TextStyle tinyBadge({
    Color? color,
    FontWeight weight = FontWeight.w600,
    double letterSpacing = 0.3,
    bool tabular = true,
  }) =>
      TextStyle(
        fontFamily: fontFamily,
        fontFamilyFallback: fontFamilyFallback,
        fontSize: 10,
        fontWeight: weight,
        height: 12 / 10,
        letterSpacing: letterSpacing,
        fontFeatures: tabular ? tabularFeatures : null,
        color: color,
      );

  static TextStyle microTag({Color? color}) => TextStyle(
        fontFamily: fontFamily,
        fontFamilyFallback: fontFamilyFallback,
        fontSize: 9,
        fontWeight: FontWeight.w700,
        height: 10 / 9,
        letterSpacing: 0.3,
        color: color,
      );
}

/// Convenient BuildContext accessors for PocketPod theme tokens.
extension PocketPodThemeContext on BuildContext {
  PocketPodColors get pocketPodColors {
    final theme = Theme.of(this);
    final ext = theme.extension<PocketPodColors>();
    if (ext != null) return ext;
    return theme.brightness == Brightness.dark
        ? PocketPodColors.dark
        : PocketPodColors.light;
  }

  bool get isCharcoalTheme => pocketPodColors.isDark;
}
