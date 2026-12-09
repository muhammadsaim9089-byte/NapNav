import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../modal_sheet_container.dart';
import '../inset_group_card.dart';
import '../../providers/settings_provider.dart';
import '../../services/tone_generator.dart';
import '../../services/alarm_service.dart';
import '../../utils/constants.dart';

/// Alarm Tone modal — tone selection list with checkmark + preview.
class AlarmToneModal extends ConsumerStatefulWidget {
  const AlarmToneModal({super.key});

  static Future<void> show(BuildContext context) {
    return ModalSheetContainer.show(
      context,
      title: 'Alarm Tone',
      child: const AlarmToneModal(),
    );
  }

  @override
  ConsumerState<AlarmToneModal> createState() => _AlarmToneModalState();
}

class _AlarmToneModalState extends ConsumerState<AlarmToneModal> {
  final AlarmService _alarmService = AlarmService();
  String? _playingToneId;

  @override
  void dispose() {
    _alarmService.stopPreview();
    _alarmService.dispose();
    super.dispose();
  }

  void _onTonePreview(String toneId) async {
    if (_playingToneId == toneId) {
      await _alarmService.stopPreview();
      setState(() => _playingToneId = null);
    } else {
      setState(() => _playingToneId = toneId);
      await _alarmService.previewTone(toneId);
      await Future.delayed(const Duration(seconds: 3));
      if (mounted && _playingToneId == toneId) {
        setState(() => _playingToneId = null);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);

    return InsetGroupCard(
      label: 'Select Alarm Tone',
      children: ToneGenerator.presets.map((tone) {
        final isSelected = settings.selectedToneId == tone.id;
        final isPlaying = _playingToneId == tone.id;

        return InsetGroupRow(
          title: tone.name,
          subtitle: tone.description,
          onTap: () =>
              ref.read(settingsProvider.notifier).setSelectedTone(tone.id),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Preview button
              GestureDetector(
                onTap: () => _onTonePreview(tone.id),
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: isPlaying
                        ? AppColors.accentSecondary.withAlpha(40)
                        : Colors.white.withAlpha(10),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    isPlaying ? Icons.stop_rounded : Icons.play_arrow_rounded,
                    color: isPlaying
                        ? AppColors.accentSecondary
                        : Colors.white54,
                    size: 20,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              // Blue checkmark (Apple Maps style)
              if (isSelected)
                const Icon(Icons.check, color: Colors.blue, size: 22)
              else
                const SizedBox(width: 22),
            ],
          ),
        );
      }).toList(),
    );
  }
}
