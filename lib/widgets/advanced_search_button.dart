import 'dart:ui';
import 'package:flutter/material.dart';
import '../utils/constants.dart';

/// Floating circular search button — bottom-left of screen.
/// Dark : bg-black/40  backdrop-blur-[30px]  border-white/10  → smoked glass
/// Light: bg-white/40  backdrop-blur-[30px]  border-white/15
/// Press: scale-down to 0.90 with spring-back
class AdvancedSearchButton extends StatefulWidget {
  final VoidCallback onTap;

  const AdvancedSearchButton({super.key, required this.onTap});

  @override
  State<AdvancedSearchButton> createState() => _AdvancedSearchButtonState();
}

class _AdvancedSearchButtonState extends State<AdvancedSearchButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _pressCtrl;
  late Animation<double> _scaleAnim;

  @override
  void initState() {
    super.initState();
    _pressCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 120),
      reverseDuration: const Duration(milliseconds: 300),
    );
    _scaleAnim = Tween<double>(begin: 1.0, end: 0.90).animate(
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
    widget.onTap();
  }
  void _onTapCancel() => _pressCtrl.reverse();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Dark : smoked-glass-refraction = black/40 fill + white/10 border
    // Light: frosted glass            = white/40 fill + white/15 border
    final Color fillTop = isDark
        ? const Color(0x14FFFFFF)   // white 8%  — specular
        : const Color(0x80FFFFFF);  // white 50% — bright specular

    final Color fillBot = isDark
        ? const Color(0x66000000)   // black 40%
        : const Color(0x66FFFFFF);  // white 40%

    final Color borderColor = isDark
        ? const Color(0x1AFFFFFF)   // white 10%
        : const Color(0x26FFFFFF);  // white 15%

    final Color iconColor = isDark ? Colors.white : AppColors.lightOnBackground;

    return GestureDetector(
      onTapDown: _onTapDown,
      onTapUp: _onTapUp,
      onTapCancel: _onTapCancel,
      child: AnimatedBuilder(
        animation: _scaleAnim,
        builder: (context, child) =>
            Transform.scale(scale: _scaleAnim.value, child: child),
        child: Container(
          width: AppUI.searchBtnSize,
          height: AppUI.searchBtnSize,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.32 : 0.14),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: ClipOval(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 30, sigmaY: 30),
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
                child: Icon(
                  Icons.search_rounded,
                  color: iconColor,
                  size: 26,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
