import 'dart:ui';
import 'package:flutter/material.dart';
import '../utils/constants.dart';
import 'liquid_animated_builder.dart';

/// A small status badge showing tracking state with a breathing dot.
class StatusBadge extends StatefulWidget {
  final bool isActive;
  final String label;

  const StatusBadge({
    super.key,
    required this.isActive,
    this.label = '',
  });

  @override
  State<StatusBadge> createState() => _StatusBadgeState();
}

class _StatusBadgeState extends State<StatusBadge>
    with SingleTickerProviderStateMixin {
  late AnimationController _breatheController;

  @override
  void initState() {
    super.initState();
    _breatheController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _breatheController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Color dotColor =
        widget.isActive ? AppColors.success : AppColors.textTertiary;
    final String text = widget.label.isNotEmpty
        ? widget.label
        : (widget.isActive ? 'Tracking Active' : 'Idle');

    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.pill),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          decoration: BoxDecoration(
            color: AppColors.glassFill,
            borderRadius: BorderRadius.circular(AppRadius.pill),
            border: Border.all(color: AppColors.glassBorder),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Breathing dot
              LiquidAnimatedBuilder(
                animation: _breatheController,
                builder: (context, _) {
                  final double opacity = widget.isActive
                      ? 0.5 + _breatheController.value * 0.5
                      : 0.4;
                  return Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: dotColor.withValues(alpha: opacity),
                      boxShadow: widget.isActive
                          ? [
                              BoxShadow(
                                color: dotColor.withValues(alpha: 0.5),
                                blurRadius: 6,
                                spreadRadius: 1,
                              )
                            ]
                          : null,
                    ),
                  );
                },
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                text,
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
