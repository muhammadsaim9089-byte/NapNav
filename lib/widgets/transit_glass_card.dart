import 'dart:ui';
import 'package:flutter/material.dart';
import '../utils/constants.dart';
import '../services/transit_repository.dart';

/// A frosted Liquid Glass card that displays real-time transit departure info.
///
/// Shows: transit mode icon, route name, headsign, countdown to departure,
/// platform info, and scheduled arrival time.
class TransitGlassCard extends StatelessWidget {
  final List<TransitDeparture> departures;

  const TransitGlassCard({super.key, required this.departures});

  @override
  Widget build(BuildContext context) {
    if (departures.isEmpty) return const SizedBox.shrink();

    // Show at most 2 upcoming departures
    final visible = departures.take(2).toList();

    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: AppColors.glassBorder, width: 1),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Colors.white.withValues(alpha: 0.12),
                Colors.white.withValues(alpha: 0.04),
              ],
            ),
            color: AppColors.glassFill,
          ),
          padding: const EdgeInsets.all(AppSpacing.sm),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: const Color(0xFF00E676).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.departure_board_rounded,
                      color: Color(0xFF00E676),
                      size: 16,
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'Nearby Transit',
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      visible.first.source == 'local' ? 'OFFLINE' : 'LIVE',
                      style: TextStyle(
                        color: visible.first.source == 'local'
                            ? const Color(0xFFFFAB40)
                            : const Color(0xFF00E676),
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 8),

              // Departure rows
              ...visible.map((dep) => _buildDepartureRow(dep)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDepartureRow(TransitDeparture dep) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          // Mode icon
          Icon(
            _modeToIcon(dep.mode),
            color: _modeToColor(dep.mode),
            size: 18,
          ),
          const SizedBox(width: 8),

          // Route badge
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: _modeToColor(dep.mode).withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              dep.routeShortName,
              style: TextStyle(
                color: _modeToColor(dep.mode),
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 8),

          // Headsign
          Expanded(
            child: Text(
              dep.headsign,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 12,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),

          // Platform chip (if available)
          if (dep.platform != null) ...[
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(3),
              ),
              child: Text(
                'P${dep.platform}',
                style: TextStyle(
                  color: AppColors.textPrimary.withValues(alpha: 0.6),
                  fontSize: 10,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            const SizedBox(width: 6),
          ],

          // Countdown
          Text(
            dep.departureCountdown,
            style: TextStyle(
              color: dep.timeUntilDeparture.inMinutes <= 2
                  ? AppColors.danger
                  : const Color(0xFF00E676),
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  IconData _modeToIcon(String mode) {
    switch (mode) {
      case 'bus':
        return Icons.directions_bus_rounded;
      case 'train':
        return Icons.train_rounded;
      case 'subway':
        return Icons.subway_rounded;
      case 'tram':
        return Icons.tram_rounded;
      default:
        return Icons.directions_transit_rounded;
    }
  }

  Color _modeToColor(String mode) {
    switch (mode) {
      case 'bus':
        return const Color(0xFF42A5F5); // Blue
      case 'train':
        return const Color(0xFFFF7043); // Orange
      case 'subway':
        return const Color(0xFFAB47BC); // Purple
      case 'tram':
        return const Color(0xFF66BB6A); // Green
      default:
        return AppColors.accentSecondary;
    }
  }
}
