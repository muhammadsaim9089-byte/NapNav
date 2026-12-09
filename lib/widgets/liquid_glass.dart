import 'dart:ui';
import 'package:flutter/material.dart';

/// Phase 2 — "Liquid Glass" Material
///
/// Spec:
///   BackdropFilter: sigmaX: 25.0, sigmaY: 25.0
///   Border-radius : 20px
///   Gradient      : LinearGradient(white@15% → transparent)
///   Border        : 0.5-width white@20%  → "glass edge" internal glow
///
/// Apply to: WeatherPill, SearchBar, NavigationBar
class LiquidGlass extends StatelessWidget {
  final Widget child;
  final double borderRadius;
  final EdgeInsetsGeometry? padding;
  final double? width;
  final double? height;
  final List<BoxShadow>? extraShadows;

  const LiquidGlass({
    super.key,
    required this.child,
    this.borderRadius = 20.0,
    this.padding,
    this.width,
    this.height,
    this.extraShadows,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // ── Glass-edge gradient: white@15% → transparent ────────────────────
    final glassGradient = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: isDark
          ? [
              Colors.white.withValues(alpha: 0.15),
              Colors.transparent,
            ]
          : [
              Colors.white.withValues(alpha: 0.40),
              Colors.white.withValues(alpha: 0.08),
            ],
    );

    // ── Glass border: 0.5-width white@20% ───────────────────────────────
    final glassBorder = Border.all(
      color: Colors.white.withValues(alpha: 0.20),
      width: 0.5,
    );

    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        boxShadow: extraShadows ??
            [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.30 : 0.10),
                blurRadius: 24,
                spreadRadius: -4,
                offset: const Offset(0, 10),
              ),
            ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: BackdropFilter(
          // Spec: sigmaX: 25.0, sigmaY: 25.0
          filter: ImageFilter.blur(sigmaX: 25.0, sigmaY: 25.0),
          child: Container(
            padding: padding,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(borderRadius),
              gradient: glassGradient,
              border: glassBorder,
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}
