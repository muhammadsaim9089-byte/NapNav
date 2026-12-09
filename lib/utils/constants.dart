import 'package:flutter/material.dart';

// ───────────────────────────────────────────────
// 🎨  Luminous Tech Design System
//     Reference: DESIGN.md + Dark_mode_code.html + Light_mode_code.html
// ───────────────────────────────────────────────

class AppColors {
  // ── Core Palette (Dark Mode) ─────────────────
  static const Color darkBackground    = Color(0xFF0A0E21); // #0A0E21
  static const Color darkSurface       = Color(0xFF1A1A2E); // surface-bright
  static const Color darkSurfaceMid    = Color(0xFF1C1F35); // surface-container
  static const Color darkSurfaceHigh   = Color(0xFF23263E); // surface-container-high
  static const Color darkOnBackground  = Color(0xFFFBF8FF); // on-background

  // ── Core Palette (Light Mode) ────────────────
  static const Color lightBackground   = Color(0xFFFBF8FF); // #fbf8ff
  static const Color lightSurface      = Color(0xFFECECFF); // surface-container
  static const Color lightSurfaceHigh  = Color(0xFFE5E6FF); // surface-container-high
  static const Color lightOnBackground = Color(0xFF161A2E); // on-background

  // ── Brand Accents ────────────────────────────
  static const Color accentPrimary   = Color(0xFF6C63FF); // Primary vivid purple
  static const Color accentSecondary = Color(0xFF00D2FF); // Electric cyan (dark mode)
  static const Color accentTertiary  = Color(0xFF7B6FFF); // Soft violet
  static const Color accentGlow      = Color(0xFF7B6FFF);

  // Light mode adjusted primaries
  static const Color lightPrimary    = Color(0xFF4D41DF);
  static const Color lightSecondary  = Color(0xFF00677F);
  static const Color lightTertiary   = Color(0xFF5343D4);

  // ── iOS 26 Liquid Glass Tokens ───────────────
  // Dark mode glass surfaces (bg-black/40 backdrop-blur-[30px])
  static const Color liqGlassDarkFill   = Color(0x66000000); // black 40%
  static const Color liqGlassDarkBorder = Color(0x1AFFFFFF); // white 10%

  // Smoked glass (bg-black/30 for lighter dark panels)
  static const Color liqSmokeFill       = Color(0x4D000000); // black 30%
  static const Color liqSmokeBorder     = Color(0x0DFFFFFF); // white 5%

  // Light mode glass (bg-white/40 backdrop-blur-[30px])
  static const Color liqGlassLightFill   = Color(0x66FFFFFF); // white 40%
  static const Color liqGlassLightBorder = Color(0x26FFFFFF); // white 15%

  // Smoked glass light (smoked-glass-refraction)
  static const Color liqSmokeLight     = Color(0x26FFFFFF); // white 15%
  static const Color liqSmokeLightBorder = Color(0x26FFFFFF);

  // Indigo-500/50 — active tint for 3D control button
  static const Color liqIndigoTint     = Color(0x80795AE6); // indigo-500 50%
  static const Color liqIndigoBorder   = Color(0x33FFFFFF); // white 20%

  // Inner specular highlight gradient colors (top-lit glass effect)
  static const Color liqSpecularDarkTop    = Color(0x0FFFFFFF); // white 6%
  static const Color liqSpecularDarkBottom = Color(0x00000000); // transparent
  static const Color liqSpecularLightTop   = Color(0x99FFFFFF); // white 60%
  static const Color liqSpecularLightBottom= Color(0x1AFFFFFF); // white 10%

  // ── Semantic Colors ──────────────────────────
  static const Color success = Color(0xFF00E676);
  static const Color danger  = Color(0xFFFF5252);
  static const Color warning = Color(0xFFFFAB40);

  // ── Legacy Static References ─────────────────
  static const Color bgDarkStatic = Color(0xFF0A0E21);
  static const Color textPrimary  = Color(0xFFFFFFFF);

  // Context-aware helpers
  static Color bgDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? darkBackground
          : lightBackground;

  static Color bgMid(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? darkSurface
          : lightSurface;

  static Color bgLight(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? const Color(0xFF16213E)
          : const Color(0xFFFFFFFF);

  // ── iOS 26 Liquid Glass fill helper ──────────
  static Color liqFill(bool isDark) =>
      isDark ? liqGlassDarkFill : liqGlassLightFill;

  static Color liqBorder(bool isDark) =>
      isDark ? liqGlassDarkBorder : liqGlassLightBorder;

  // ── Legacy glass tokens (for backward compat) ─
  static Color get glassFill    => Colors.white.withAlpha(20);
  static Color get glassBorder  => Colors.white.withAlpha(38);
  static Color get glassHighlight => Colors.white.withAlpha(64);
  static Color get glassFillDeep  => Colors.white.withAlpha(30);
  static Color get glassFillLight => Colors.white.withAlpha(15);
  static Color get glassShadow    => Colors.black.withAlpha(51);
  static Color get textSecondary  => Colors.white.withAlpha(153);
  static Color get textTertiary   => Colors.white.withAlpha(89);

  // ── Background Gradients ─────────────────────
  static LinearGradient backgroundGradient(BuildContext context) {
    if (Theme.of(context).brightness == Brightness.dark) {
      return const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF0A0E21), Color(0xFF1A1A2E), Color(0xFF16213E)],
      );
    } else {
      return const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFF2F4EC), Color(0xFFE8EDE4), Color(0xFFDDE3D5)],
      );
    }
  }

  static const LinearGradient backgroundGradientStatic = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF0A0E21), Color(0xFF1A1A2E), Color(0xFF16213E)],
  );
}

// ───────────────────────────────────────────────
// 🔤  Typography
//     headline: Space Grotesk  |  body/label: Manrope
// ───────────────────────────────────────────────

class AppFonts {
  static const String headline = 'SpaceGrotesk';
  static const String body     = 'Manrope';
}

// ───────────────────────────────────────────────
// 📏  Spacing & Radius
// ───────────────────────────────────────────────

class AppSpacing {
  static const double xs  = 4;
  static const double sm  = 8;
  static const double md  = 16;
  static const double lg  = 24;
  static const double xl  = 32;
  static const double xxl = 48;
}

class AppRadius {
  static const double xs   = 8;
  static const double sm   = 12;
  static const double md   = 20;
  static const double lg   = 28;
  static const double xl   = 36;
  static const double pill = 100;
}

// ───────────────────────────────────────────────
// 🎨  Icon & Control Sizes
// ───────────────────────────────────────────────

class AppUI {
  static const double searchBtnSize   = 56.0; // w-14 h-14
  static const double navIconSize     = 26.0; // text-[26px] reference
  static const double controlIconSize = 20.0; // text-xl reference
  static const double navPillHeight   = 60.0; // py-3 + icon
  static const double controlPillWidth = 50.0;
  static const double sideButtonSize  = 48.0; // w-12 h-12
}

// ───────────────────────────────────────────────
// 🔢  Tracking Thresholds
// ───────────────────────────────────────────────

class AppDefaults {
  static const double alertDistanceMeters  = 1000;
  static const double safetyBufferMeters   = 200;
  static double get effectiveTriggerDistance =>
      alertDistanceMeters + safetyBufferMeters;

  static const double softWakeBufferMeters = 500;
  static const int distanceFilterFar  = 100;
  static const int distanceFilterMid  = 50;
  static const int distanceFilterNear = 10;
  static const int locationIntervalSeconds = 5;

  static const double defaultZoom = 14.0;
  static const double defaultLat  = 28.6139;
  static const double defaultLng  = 77.2090;

  /// Set to false once a valid Google Maps API key is configured.
  static const bool useMockMap = true;
}
