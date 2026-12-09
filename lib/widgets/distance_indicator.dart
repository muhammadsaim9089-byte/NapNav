import 'dart:math';
import 'package:flutter/material.dart';
import '../utils/constants.dart';
import '../widgets/liquid_animated_builder.dart';

/// A circular progress ring that shows how close you are to your destination.
class DistanceIndicator extends StatefulWidget {
  /// Distance remaining in meters.
  final double distanceMeters;

  /// Total initial distance in meters (for percentage calc).
  final double totalDistanceMeters;

  const DistanceIndicator({
    super.key,
    required this.distanceMeters,
    required this.totalDistanceMeters,
  });

  @override
  State<DistanceIndicator> createState() => _DistanceIndicatorState();
}

class _DistanceIndicatorState extends State<DistanceIndicator>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  String _formatDistance(double meters) {
    if (meters >= 1000) {
      return '${(meters / 1000).toStringAsFixed(1)} km';
    }
    return '${meters.toInt()} m';
  }

  @override
  Widget build(BuildContext context) {
    final double progress = widget.totalDistanceMeters > 0
        ? 1.0 -
            (widget.distanceMeters / widget.totalDistanceMeters).clamp(0.0, 1.0)
        : 0.0;

    final bool isClose =
        widget.distanceMeters <= AppDefaults.effectiveTriggerDistance;

    final Color ringColor = isClose ? AppColors.danger : AppColors.accentSecondary;

    return LiquidAnimatedBuilder(
      animation: _pulseController,
      builder: (context, child) {
        final double pulse = isClose ? (0.95 + _pulseController.value * 0.05) : 1.0;

        return Transform.scale(
          scale: pulse,
          child: SizedBox(
            width: 220,
            height: 220,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Glow behind ring
                if (isClose)
                  Container(
                    width: 200,
                    height: 200,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.danger.withValues(alpha: 0.3 + _pulseController.value * 0.2),
                          blurRadius: 40,
                          spreadRadius: 8,
                        ),
                      ],
                    ),
                  ),

                // Background ring
                CustomPaint(
                  size: const Size(200, 200),
                  painter: _RingPainter(
                    progress: 1.0,
                    color: Colors.white.withValues(alpha: 0.08),
                    strokeWidth: 8,
                  ),
                ),

                // Progress ring
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: progress),
                  duration: const Duration(milliseconds: 800),
                  curve: Curves.easeOutCubic,
                  builder: (context, value, _) {
                    return CustomPaint(
                      size: const Size(200, 200),
                      painter: _RingPainter(
                        progress: value,
                        color: ringColor,
                        strokeWidth: 8,
                        hasGlow: true,
                      ),
                    );
                  },
                ),

                // Center text
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _formatDistance(widget.distanceMeters),
                      style: TextStyle(
                        color: isClose ? AppColors.danger : AppColors.textPrimary,
                        fontSize: 36,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -1,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isClose ? 'ARRIVING SOON' : 'remaining',
                      style: TextStyle(
                        color: isClose
                            ? AppColors.danger.withValues(alpha: 0.8)
                            : AppColors.textSecondary,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        letterSpacing: 1.5,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Custom painter for the circular progress ring.
class _RingPainter extends CustomPainter {
  final double progress;
  final Color color;
  final double strokeWidth;
  final bool hasGlow;

  _RingPainter({
    required this.progress,
    required this.color,
    this.strokeWidth = 6,
    this.hasGlow = false,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - strokeWidth) / 2;

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    if (hasGlow) {
      final glowPaint = Paint()
        ..color = color.withValues(alpha: 0.3)
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth + 6
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -pi / 2,
        2 * pi * progress,
        false,
        glowPaint,
      );
    }

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -pi / 2,
      2 * pi * progress,
      false,
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.color != color;
  }
}
