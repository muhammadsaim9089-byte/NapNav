import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import '../utils/constants.dart';

/// Phase 1 + Phase 3 — Adaptive Floating Navigation with "Gloop" Physics
///
/// Layout: Single flexible container, Bottom Center, SafeArea-aware.
/// Items: [ Search | Bus | Alarm★ | Shield | Profile ]
///
/// The "Gloop" selection indicator uses dual-spring physics:
///   Leading  spring: stiffness 350, damping 20 — reaches target FIRST
///   Trailing spring: stiffness 180, damping 20 — follows with delay
///
/// This creates organic "squash and stretch":
///   1. Indicator elongates toward target (leading edge races ahead)
///   2. Trailing edge snaps forward (indicator contracts)
///   3. Leading edge overshoots slightly past target
///   4. Settles into centered position with damped oscillation
///
/// Reference: Images 1, 2, 3 — iOS Contacts, App Store, WhatsApp tab bars
class GloopNavBar extends StatefulWidget {
  final int selectedIndex;
  final Function(int) onItemSelected;
  final VoidCallback? onSearchTap;

  const GloopNavBar({
    super.key,
    required this.selectedIndex,
    required this.onItemSelected,
    this.onSearchTap,
  });

  @override
  State<GloopNavBar> createState() => _GloopNavBarState();
}

class _GloopNavBarState extends State<GloopNavBar>
    with TickerProviderStateMixin {
  // ── Nav items (0=Search is action-only, 1–4 are selectable) ────────────
  static const List<IconData> _icons = [
    Icons.search_rounded,              // 0 — Search (triggers overlay)
    Icons.directions_bus_rounded,      // 1 — Saved Routes
    Icons.alarm_rounded,               // 2 — Alarm (default active)
    Icons.shield_rounded,              // 3 — Tether/Shield
    Icons.person_rounded,              // 4 — Profile (custom badge)
  ];

  static const List<String> _labels = [
    'Search', 'Routes', 'Alarm', 'Shield', 'Profile',
  ];

  static const int _itemCount = 5;

  // ── Gloop Spring Controllers ───────────────────────────────────────────
  // Leading edge: fast spring (reaches target first → causes stretch)
  late AnimationController _leadCtrl;
  // Trailing edge: slow spring (follows → causes contraction)
  late AnimationController _trailCtrl;

  double _leadX = 0;   // Leading edge center X (normalized 0..1)
  double _trailX = 0;  // Trailing edge center X (normalized 0..1)

  // ── Spring Constants ───────────────────────────────────────────────────
  // stiffness 350 / damping 20: Firm snap with 2-3px overshoot.
  //   Creates a decisive "flick" on the leading edge.
  // stiffness 180 / damping 20: Softer follow, ~60ms lag.
  //   The lag between lead and trail IS the "gloop" stretch.
  static const _leadSpring = SpringDescription(
    mass: 1.0,
    stiffness: 350,
    damping: 20,
  );
  static const _trailSpring = SpringDescription(
    mass: 1.0,
    stiffness: 180,
    damping: 20,
  );

  @override
  void initState() {
    super.initState();
    final normalizedTarget = _normalizedX(widget.selectedIndex);
    _leadX = normalizedTarget;
    _trailX = normalizedTarget;

    _leadCtrl = AnimationController.unbounded(vsync: this)
      ..value = normalizedTarget
      ..addListener(_onLeadUpdate);

    _trailCtrl = AnimationController.unbounded(vsync: this)
      ..value = normalizedTarget
      ..addListener(_onTrailUpdate);
  }

  @override
  void didUpdateWidget(GloopNavBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedIndex != widget.selectedIndex) {
      _animateGloop(widget.selectedIndex);
    }
  }

  @override
  void dispose() {
    _leadCtrl.dispose();
    _trailCtrl.dispose();
    super.dispose();
  }

  /// Convert item index to normalized X position (0.0 = leftmost, 1.0 = rightmost)
  double _normalizedX(int index) {
    if (_itemCount <= 1) return 0.5;
    return index / (_itemCount - 1);
  }

  /// Drive the dual-spring gloop animation
  void _animateGloop(int targetIndex) {
    final target = _normalizedX(targetIndex);

    // Leading edge: fast spring → reaches target first
    _leadCtrl.animateWith(SpringSimulation(
      _leadSpring,
      _leadX,
      target,
      _leadCtrl.velocity,
    ));

    // Trailing edge: slow spring → follows with organic delay
    // The delay between these two springs creates the "gloop" stretch effect
    _trailCtrl.animateWith(SpringSimulation(
      _trailSpring,
      _trailX,
      target,
      _trailCtrl.velocity,
    ));
  }

  void _onLeadUpdate() => setState(() => _leadX = _leadCtrl.value);
  void _onTrailUpdate() => setState(() => _trailX = _trailCtrl.value);

  void _handleTap(int index) {
    HapticFeedback.lightImpact();
    if (index == 0) {
      // Search: trigger overlay, don't move gloop
      widget.onSearchTap?.call();
    } else {
      widget.onItemSelected(index);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final screenW = MediaQuery.of(context).size.width;

    // Responsive width: fills most of the screen with side margins
    final barWidth = (screenW - 48).clamp(280.0, 420.0);
    final itemW = barWidth / _itemCount;
    const barH = 64.0;

    // ── Liquid Glass tokens ──────────────────────────────────────────────
    final glassGradient = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: isDark
          ? [Colors.white.withValues(alpha: 0.15), Colors.transparent]
          : [Colors.white.withValues(alpha: 0.40), Colors.white.withValues(alpha: 0.08)],
    );

    final glassBorder = Border.all(
      color: Colors.white.withValues(alpha: 0.20),
      width: 0.5,
    );

    return Container(
      height: barH,
      width: barWidth,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.12),
            blurRadius: 30,
            spreadRadius: -6,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 25.0, sigmaY: 25.0),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              gradient: glassGradient,
              border: glassBorder,
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                // ── GLOOP INDICATOR ──────────────────────────────────
                _buildGloopIndicator(isDark, barWidth, itemW, barH),

                // ── NAV ITEMS ROW ────────────────────────────────────
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: List.generate(
                    _itemCount,
                    (i) => _buildItem(i, isDark, itemW),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// The "gloop" — a soft blurred iridescent rectangle driven by dual springs
  Widget _buildGloopIndicator(bool isDark, double barW, double itemW, double barH) {
    // Compute the gloop's left and right edges from the two springs
    final double leftX = (_leadX < _trailX ? _leadX : _trailX) * (barW - itemW);
    final double rightX = (_leadX > _trailX ? _leadX : _trailX) * (barW - itemW) + itemW;

    // Squash & stretch: the gloop width expands when the springs diverge
    final double gloopLeft = leftX + 4;   // 4px inner padding
    final double gloopWidth = (rightX - leftX) - 8; // 8px total padding
    final double gloopH = barH - 12;

    return Positioned(
      left: gloopLeft,
      top: 6,
      child: Container(
        width: gloopWidth.clamp(itemW - 8, barW),
        height: gloopH,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          // Iridescent fill: subtle indigo-to-cyan tint
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: isDark
                ? [
                    const Color(0xFF6366F1).withValues(alpha: 0.20),
                    const Color(0xFF00D2FF).withValues(alpha: 0.10),
                  ]
                : [
                    const Color(0xFF6366F1).withValues(alpha: 0.15),
                    const Color(0xFF00D2FF).withValues(alpha: 0.08),
                  ],
          ),
          // Glass edge highlight
          border: Border.all(
            color: Colors.white.withValues(alpha: isDark ? 0.12 : 0.25),
            width: 0.5,
          ),
          boxShadow: [
            BoxShadow(
              color: AppColors.accentPrimary.withValues(alpha: 0.18),
              blurRadius: 12,
              spreadRadius: 1,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildItem(int index, bool isDark, double itemW) {
    // Search (0) is never "active" for selection purposes
    final isActive = index != 0 && widget.selectedIndex == index;
    final isSearch = index == 0;
    final isProfile = index == 4;

    if (isProfile) return _buildProfileBadge(isActive, isDark, itemW);

    Color iconColor;
    if (isSearch) {
      iconColor = isDark ? Colors.white.withValues(alpha: 0.70) : AppColors.lightOnBackground;
    } else if (isActive) {
      iconColor = isDark ? const Color(0xFF818CF8) : const Color(0xFF4F46E5);
    } else {
      iconColor = isDark
          ? Colors.white.withValues(alpha: 0.50)
          : AppColors.lightOnBackground.withValues(alpha: 0.45);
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
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(_icons[index], color: iconColor, size: AppUI.navIconSize),
              if (isActive) ...[
                const SizedBox(height: 2),
                Text(
                  _labels[index],
                  style: TextStyle(
                    color: iconColor,
                    fontSize: 9,
                    fontWeight: FontWeight.w600,
                    fontFamily: AppFonts.body,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProfileBadge(bool isActive, bool isDark, double itemW) {
    return GestureDetector(
      onTap: () => _handleTap(4),
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        width: itemW,
        child: AnimatedScale(
          scale: isActive ? 1.08 : 1.0,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOutBack,
          child: Center(
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF6366F1), Color(0xFF00D2FF)],
                ),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.20),
                  width: 1.5,
                ),
                boxShadow: isActive
                    ? [
                        BoxShadow(
                          color: AppColors.accentPrimary.withValues(alpha: 0.35),
                          blurRadius: 10,
                        ),
                      ]
                    : null,
              ),
              child: const Center(
                child: Text(
                  'SM',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    fontFamily: 'SpaceGrotesk',
                    height: 1.0,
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
