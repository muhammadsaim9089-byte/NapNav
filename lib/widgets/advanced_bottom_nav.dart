import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../utils/constants.dart';

/// iOS 26 Liquid Glass Bottom Navigation Pill
///
/// Reference layout (right-aligned, bottom-right):
///   [ Bus ] [ Alarm★ ] [ Shield ] [ SM Avatar ]
///
/// Design tokens:
///   Dark : bg-black/40  backdrop-blur-[30px]  border-white/10
///   Light: bg-white/40  backdrop-blur-[30px]  border-white/15
///
/// Active state (index=1, Alarm):
///   Dark : inner bg-white/10 rounded-full, icon color indigo-400
///   Light: inner bg-white/40 rounded-full, icon color indigo-500 (filled)
///
/// Profile badge (index=3):
///   Dark : gradient indigo-500→cyan, border-white/20
///   Light: solid #6C63FF, ring-2 ring-indigo-400, glow shadow
///
/// The liquid sliding highlight uses AnimatedAlign with Curves.elasticOut.
class AdvancedBottomNav extends StatefulWidget {
  final int selectedIndex;
  final Function(int) onItemSelected;

  const AdvancedBottomNav({
    super.key,
    required this.selectedIndex,
    required this.onItemSelected,
  });

  @override
  State<AdvancedBottomNav> createState() => _AdvancedBottomNavState();
}

class _AdvancedBottomNavState extends State<AdvancedBottomNav>
    with SingleTickerProviderStateMixin {
  // Indices: 0=Bus(SavedRoutes)  1=Alarm(active)  2=Shield  3=Profile
  static const List<IconData> _icons = [
    Icons.directions_bus_rounded,       // 0 – Bus  → Saved Routes
    Icons.alarm_rounded,                // 1 – Alarm (default active)
    Icons.shield_rounded,               // 2 – Shield
    Icons.person_rounded,               // 3 – Profile avatar (rendered specially)
  ];

  late AnimationController _pressCtrl;

  @override
  void initState() {
    super.initState();
    _pressCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 80),
      reverseDuration: const Duration(milliseconds: 200),
    );
  }

  @override
  void dispose() {
    _pressCtrl.dispose();
    super.dispose();
  }

  void _handleTap(int index) {
    HapticFeedback.lightImpact();
    widget.onItemSelected(index);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const double itemW = 58.0;
    const int count    = 4;
    const double totalW = itemW * count;

    // ── iOS 26 Liquid Glass tokens ───────────────────────────────────────
    final Color glassTop = isDark
        ? const Color(0x0FFFFFFF)   // white 6%  — specular rim
        : const Color(0x80FFFFFF);  // white 50% — bright frosted top

    final Color glassMid = isDark
        ? const Color(0x4D000000)   // black 30%
        : const Color(0x4DFFFFFF);  // white 30%

    final Color glassBorder = isDark
        ? const Color(0x1AFFFFFF)   // white 10%
        : const Color(0x26FFFFFF);  // white 15%

    return Container(
      height: AppUI.navPillHeight,
      width: totalW,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.pill),
        boxShadow: [
          // Primary drop shadow
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.12),
            blurRadius: 30,
            spreadRadius: -6,
            offset: const Offset(0, 12),
          ),
          // Subtle ambient shadow
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.15 : 0.06),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.pill),
        child: BackdropFilter(
          // iOS 26 blur — 30px matches reference backdrop-blur-[30px]
          filter: ImageFilter.blur(sigmaX: 30, sigmaY: 30),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.pill),
              // Specular gradient — gives the top-lit Liquid Glass edge
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.center,
                colors: [glassTop, glassMid],
                stops: const [0.0, 0.5],
              ),
              border: Border.all(color: glassBorder, width: 1.0),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                // ── Liquid sliding highlight behind active icon ─────────
                AnimatedAlign(
                  alignment: Alignment(
                    -1.0 + widget.selectedIndex * (2.0 / (count - 1)),
                    0.0,
                  ),
                  duration: const Duration(milliseconds: 380),
                  curve: Curves.elasticOut,
                  child: Container(
                    width: itemW - 10,
                    height: AppUI.navPillHeight - 10,
                    margin: const EdgeInsets.symmetric(horizontal: 5),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      // Active bubble: white/10 dark, white/40 light
                      color: isDark
                          ? const Color(0x1AFFFFFF)
                          : const Color(0x66FFFFFF),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.accentPrimary.withValues(alpha: 0.18),
                          blurRadius: 8,
                          spreadRadius: 1,
                        ),
                      ],
                    ),
                  ),
                ),

                // ── Nav item row ──────────────────────────────────────
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: List.generate(count, (i) => _buildItem(i, isDark, itemW)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildItem(int index, bool isDark, double itemW) {
    final bool isActive = widget.selectedIndex == index;
    final bool isProfile = index == 3;

    // Profile gets a custom avatar badge
    if (isProfile) return _buildProfileBadge(isActive, isDark, itemW);
    // All other items: icon with active tint
    return _buildIconItem(index, isActive, isDark, itemW);
  }

  Widget _buildIconItem(int index, bool isActive, bool isDark, double itemW) {
    // Active alarm icon: indigo-400 (dark) / indigo-500 filled (light)
    Color iconColor;
    if (isActive) {
      iconColor = isDark
          ? const Color(0xFF818CF8)  // indigo-400
          : const Color(0xFF4F46E5); // indigo-500
    } else {
      iconColor = isDark
          ? Colors.white.withValues(alpha: 0.55)
          : AppColors.lightOnBackground.withValues(alpha: 0.50);
    }

    return GestureDetector(
      onTap: () => _handleTap(index),
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        width: itemW,
        child: AnimatedScale(
          scale: isActive ? 1.10 : 1.0,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOutBack,
          child: Center(
            child: Icon(
              _icons[index],
              color: iconColor,
              size: AppUI.navIconSize,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildProfileBadge(bool isActive, bool isDark, double itemW) {
    // Dark : gradient indigo→cyan + white/20 border
    // Light: solid #6C63FF + indigo ring + glow shadow
    final Widget badge = isDark
        ? Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFF6366F1), // indigo-500
                  Color(0xFF00D2FF), // secondary cyan
                ],
              ),
              border: Border.all(
                color: const Color(0x33FFFFFF), // white/20
                width: 1.5,
              ),
              boxShadow: isActive
                  ? [
                      BoxShadow(
                        color: AppColors.accentPrimary.withValues(alpha: 0.35),
                        blurRadius: 10,
                        spreadRadius: 1,
                      ),
                    ]
                  : null,
            ),
            child: const Center(
              child: Text(
                'SM',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  fontFamily: 'SpaceGrotesk',
                  height: 1.0,
                ),
              ),
            ),
          )
        : Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFF6C63FF),
              border: Border.all(
                color: const Color(0x33FFFFFF), // white/20
                width: 1.5,
              ),
              boxShadow: [
                // Glowing indigo ring
                BoxShadow(
                  color: const Color(0xFF6C63FF).withValues(alpha: 0.40),
                  blurRadius: 12,
                  spreadRadius: 1,
                ),
                // Subtle ring
                BoxShadow(
                  color: const Color(0xFF818CF8).withValues(alpha: 0.55),
                  blurRadius: 0,
                  spreadRadius: 2,
                ),
              ],
            ),
            child: const Center(
              child: Text(
                'SM',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  fontFamily: 'SpaceGrotesk',
                  height: 1.0,
                ),
              ),
            ),
          );

    return GestureDetector(
      onTap: () => _handleTap(3),
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        width: itemW,
        child: AnimatedScale(
          scale: isActive ? 1.08 : 1.0,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOutBack,
          child: Center(child: badge),
        ),
      ),
    );
  }
}
