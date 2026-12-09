import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../utils/constants.dart';
import '../widgets/inset_group_card.dart';
import '../widgets/modals/settings_modal.dart';
import '../widgets/modals/alert_proximity_modal.dart';
import '../widgets/modals/alarm_tone_modal.dart';
import '../widgets/modals/biometrics_modal.dart';

/// Apple Maps-style profile popup — navigation hub for settings modals.
///
/// Tapping any menu row dismisses this popup and opens the corresponding
/// modal bottom sheet. On dismissal of the sub-modal, the user returns
/// to the map (home screen).
class ProfileQuickInfo extends ConsumerWidget {
  const ProfileQuickInfo({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return DraggableScrollableSheet(
      initialChildSize: 0.55,
      minChildSize: 0.35,
      maxChildSize: 0.75,
      builder: (context, scrollController) {
        return ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 25, sigmaY: 25),
            child: Container(
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF1C1C1E).withAlpha(240)
                    : const Color(0xFFF2F5F8).withAlpha(240),
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(32)),
                border: Border(
                  top: BorderSide(
                    color: Colors.white.withAlpha(25),
                    width: 0.5,
                  ),
                ),
              ),
              child: ListView(
                controller: scrollController,
                padding: const EdgeInsets.all(AppSpacing.lg),
                children: [
                  // ── Handle ──────────────────────────────
                  Center(
                    child: Container(
                      width: 40,
                      height: 5,
                      decoration: BoxDecoration(
                        color: Colors.white.withAlpha(50),
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),

                  // ── Profile Header ──────────────────────
                  Row(
                    children: [
                      Container(
                        width: 64,
                        height: 64,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            colors: [
                              AppColors.accentPrimary,
                              AppColors.accentSecondary
                            ],
                          ),
                        ),
                        child: const Center(
                          child: Text(
                            'SM',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'User Profile',
                            style: TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            'NapNav Explorer',
                            style:
                                TextStyle(color: Colors.white60, fontSize: 14),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xl),

                  // ── Navigation Menu ─────────────────────
                  InsetGroupCard(
                    children: [
                      InsetGroupRow(
                        title: 'Settings',
                        leadingIcon: Icons.settings_rounded,
                        leadingIconColor: Colors.white70,
                        trailing: const Icon(Icons.chevron_right_rounded,
                            color: Colors.white38, size: 22),
                        onTap: () => _openModal(context, SettingsModal.show),
                      ),
                      InsetGroupRow(
                        title: 'Alert Proximity',
                        leadingIcon: Icons.near_me_rounded,
                        leadingIconColor: AppColors.accentPrimary,
                        trailing: const Icon(Icons.chevron_right_rounded,
                            color: Colors.white38, size: 22),
                        onTap: () =>
                            _openModal(context, AlertProximityModal.show),
                      ),
                      InsetGroupRow(
                        title: 'Alarm Tone',
                        leadingIcon: Icons.music_note_rounded,
                        leadingIconColor: AppColors.warning,
                        trailing: const Icon(Icons.chevron_right_rounded,
                            color: Colors.white38, size: 22),
                        onTap: () =>
                            _openModal(context, AlarmToneModal.show),
                      ),
                      InsetGroupRow(
                        title: 'Biometrics',
                        leadingIcon: Icons.fingerprint_rounded,
                        leadingIconColor: AppColors.success,
                        trailing: const Icon(Icons.chevron_right_rounded,
                            color: Colors.white38, size: 22),
                        onTap: () =>
                            _openModal(context, BiometricsModal.show),
                      ),
                      InsetGroupRow(
                        title: 'Commute Intelligence',
                        leadingIcon: Icons.psychology_rounded,
                        leadingIconColor: AppColors.accentSecondary,
                        trailing: const Icon(Icons.chevron_right_rounded,
                            color: Colors.white38, size: 22),
                        onTap: () {
                          Navigator.of(context).pop();
                          Navigator.of(context).pushNamed('/route-learning');
                        },
                      ),
                    ],
                  ),

                  const SizedBox(height: AppSpacing.xxl),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  /// Dismiss this popup, then open the target modal.
  void _openModal(
      BuildContext context, Future<void> Function(BuildContext) showFn) {
    // Capture the overlay context before the async gap
    final overlayContext = Navigator.of(context).overlay?.context;
    Navigator.of(context).pop(); // Dismiss ProfileQuickInfo

    if (overlayContext == null) return;

    // Short delay to let dismiss animation complete before opening new modal
    Future.delayed(const Duration(milliseconds: 250), () {
      if (overlayContext.mounted) {
        showFn(overlayContext);
      }
    });
  }
}
