import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../utils/constants.dart';

/// Right-side vertical control stack — 3 individual circular buttons.
///
/// Reference layout (top → bottom):  Compass · 3D · Earth
///
/// Dark mode:
///   Compass & Earth: bg-black/40  backdrop-blur-[40px]  border-white/10
///   3D (active tint): bg-indigo-500/50  border-white/20
///
/// Light mode:
///   Compass & Earth: smoked-glass-refraction = white/15 + backdrop-blur
///   3D: same indigo tint in both modes
///
/// Spacing: space-y-4 (16px gap between buttons)
/// Size: w-12 h-12 (48×48) rounded-full
class AdvancedSidePill extends StatelessWidget {
  final bool isSatellite;
  final VoidCallback onLocationTap;  // kept for API compat (Earth now toggles)
  final VoidCallback onEarthTap;
  final VoidCallback onCompassTap;

  const AdvancedSidePill({
    super.key,
    required this.isSatellite,
    required this.onLocationTap,
    required this.onEarthTap,
    required this.onCompassTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // ── Compass (top) — inactive ───────────────────────────────
        _CircleControlButton(
          icon: Icons.explore_rounded,
          tooltip: 'Compass',
          isActive: false,
          isIndigoTint: false,
          isDark: isDark,
          onTap: onCompassTap,
        ),
        const SizedBox(height: 16),

        // ── 3D (middle) — always indigo-tinted ────────────────────
        _CircleControlButton(
          icon: Icons.view_in_ar_rounded,
          tooltip: '3D View',
          isActive: true,
          isIndigoTint: true,
          isDark: isDark,
          onTap: onLocationTap, // 3D tap → location re-center in reference
        ),
        const SizedBox(height: 16),

        // ── Earth / Satellite (bottom) ─────────────────────────────
        _CircleControlButton(
          icon: Icons.public_rounded,
          tooltip: 'Earth',
          isActive: isSatellite,
          isIndigoTint: false,
          isDark: isDark,
          onTap: onEarthTap,
        ),
      ],
    );
  }
}

/// Single 48×48 circular Liquid Glass button.
class _CircleControlButton extends StatefulWidget {
  final IconData icon;
  final String tooltip;
  final bool isActive;
  final bool isIndigoTint;
  final bool isDark;
  final VoidCallback onTap;

  const _CircleControlButton({
    required this.icon,
    required this.tooltip,
    required this.isActive,
    required this.isIndigoTint,
    required this.isDark,
    required this.onTap,
  });

  @override
  State<_CircleControlButton> createState() => _CircleControlButtonState();
}

class _CircleControlButtonState extends State<_CircleControlButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _pressCtrl;
  late Animation<double> _scaleAnim;

  @override
  void initState() {
    super.initState();
    _pressCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 100),
      reverseDuration: const Duration(milliseconds: 250),
    );
    _scaleAnim = Tween<double>(begin: 1.0, end: 0.88).animate(
      CurvedAnimation(parent: _pressCtrl, curve: Curves.easeOut),
    );
  }

  @override
  void dispose() {
    _pressCtrl.dispose();
    super.dispose();
  }

  void _onTapDown(TapDownDetails _) => _pressCtrl.forward();
  void _onTapUp(TapUpDetails _) {
    _pressCtrl.reverse();
    HapticFeedback.lightImpact();
    widget.onTap();
  }
  void _onTapCancel() => _pressCtrl.reverse();

  @override
  Widget build(BuildContext context) {
    // ── Fill colors ──────────────────────────────────────────────────────
    // Indigo-tinted button (3D): same in both modes
    // Dark inactive  : bg-black/40  + white/10 border
    // Light inactive : smoked-glass = white/15 + white/15 border
    final Color fillTop;
    final Color fillBot;
    final Color borderColor;
    final Color iconColor;

    if (widget.isIndigoTint) {
      // bg-indigo-500/50 backdrop-blur border-white/20
      fillTop = const Color(0x33818CF8); // indigo lighter specular
      fillBot = const Color(0x80795AE6); // indigo-500 50%
      borderColor = const Color(0x33FFFFFF); // white/20
      iconColor = Colors.white;
    } else if (widget.isDark) {
      // Dark inactive: smoked glass (black/40)
      fillTop = const Color(0x0FFFFFFF); // white 6% specular
      fillBot = const Color(0x66000000); // black 40%
      borderColor = const Color(0x1AFFFFFF); // white/10
      iconColor = widget.isActive
          ? AppColors.accentSecondary
          : Colors.white.withValues(alpha: 0.70);
    } else {
      // Light inactive: smoked-glass-refraction (white/15)
      fillTop = const Color(0x40FFFFFF); // white 25% specular top
      fillBot = const Color(0x26FFFFFF); // white 15%
      borderColor = const Color(0x26FFFFFF); // white/15
      iconColor = widget.isActive
          ? AppColors.accentSecondary
          : AppColors.lightOnBackground.withValues(alpha: 0.70);
    }

    return Tooltip(
      message: widget.tooltip,
      preferBelow: false,
      child: GestureDetector(
        onTapDown: _onTapDown,
        onTapUp: _onTapUp,
        onTapCancel: _onTapCancel,
        child: AnimatedBuilder(
          animation: _scaleAnim,
          builder: (context, child) =>
              Transform.scale(scale: _scaleAnim.value, child: child),
          child: Container(
            width: AppUI.sideButtonSize,
            height: AppUI.sideButtonSize,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: widget.isDark ? 0.30 : 0.10),
                  blurRadius: 16,
                  offset: const Offset(4, 4),
                ),
                if (widget.isIndigoTint)
                  BoxShadow(
                    color: const Color(0xFF6366F1).withValues(alpha: 0.25),
                    blurRadius: 12,
                    spreadRadius: 1,
                  ),
              ],
            ),
            child: ClipOval(
              child: BackdropFilter(
                // dark: backdrop-blur-[40px], light: backdrop-blur-[40px]
                filter: ImageFilter.blur(sigmaX: 40, sigmaY: 40),
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [fillTop, fillBot],
                      stops: const [0.0, 0.5],
                    ),
                    border: Border.all(color: borderColor, width: 1.0),
                  ),
                  child: Center(
                    child: Icon(
                      widget.icon,
                      color: iconColor,
                      size: AppUI.controlIconSize,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
