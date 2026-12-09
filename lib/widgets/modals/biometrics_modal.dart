import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../modal_sheet_container.dart';
import '../inset_group_card.dart';
import '../../providers/settings_provider.dart';
import '../../utils/constants.dart';

/// Biometrics modal — feature description + toggle.
class BiometricsModal extends ConsumerWidget {
  const BiometricsModal({super.key});

  static Future<void> show(BuildContext context) {
    return ModalSheetContainer.show(
      context,
      title: 'Biometrics',
      child: const BiometricsModal(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);

    return Column(
      children: [
        // ── Info Card ──────────────────────────────
        InsetGroupCard(
          label: 'About Biometric Unlock',
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.accentPrimary.withAlpha(25),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.fingerprint_rounded,
                          color: AppColors.accentPrimary,
                          size: 28,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          'Stay Alert, Stay Safe',
                          style: TextStyle(
                            color: Colors.white.withAlpha(230),
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            fontFamily: AppFonts.headline,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Require FaceID or TouchID to dismiss the alarm. This '
                    'prevents accidental sleep-throughs by ensuring you are '
                    'fully awake before the alarm can be silenced.',
                    style: TextStyle(
                      color: Colors.white.withAlpha(160),
                      fontSize: 14,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),

        const SizedBox(height: 24),

        // ── Toggle Card ────────────────────────────
        InsetGroupCard(
          children: [
            InsetGroupRow(
              title: 'Biometric Unlock',
              subtitle: settings.requireBiometrics
                  ? 'FaceID/TouchID required to dismiss alarm'
                  : 'Alarm can be dismissed without biometrics',
              leadingIcon: Icons.lock_rounded,
              leadingIconColor: settings.requireBiometrics
                  ? AppColors.success
                  : Colors.white38,
              trailing: Switch(
                value: settings.requireBiometrics,
                activeThumbColor: AppColors.accentSecondary,
                inactiveThumbColor: Colors.white38,
                inactiveTrackColor: Colors.white.withAlpha(25),
                onChanged: (value) => ref
                    .read(settingsProvider.notifier)
                    .setRequireBiometrics(value),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
