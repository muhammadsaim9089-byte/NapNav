import 'dart:ui';
import 'package:flutter/material.dart';
import '../models/poi_reminder_model.dart';
import '../services/database_service.dart';
import '../widgets/glass_card.dart';
import '../widgets/glass_button.dart';
import '../widgets/destination_search.dart';
import '../utils/constants.dart';

class PoiRemindersScreen extends StatefulWidget {
  const PoiRemindersScreen({super.key});

  @override
  State<PoiRemindersScreen> createState() => _PoiRemindersScreenState();
}

class _PoiRemindersScreenState extends State<PoiRemindersScreen> {
  List<PoiReminder> _reminders = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadReminders();
  }

  Future<void> _loadReminders() async {
    setState(() => _isLoading = true);
    final list = await DatabaseService.instance.fetchAllPoiReminders();
    setState(() {
      _reminders = list;
      _isLoading = false;
    });
  }

  Future<void> _deleteReminder(int id) async {
    await DatabaseService.instance.deletePoiReminder(id);
    _loadReminders();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('POI Reminder deleted')),
    );
  }

  Future<void> _toggleActive(PoiReminder poi) async {
    await DatabaseService.instance.togglePoiActive(poi.id!, !poi.isActive);
    _loadReminders();
  }

  void _showAddReminderDialog() {
    showDialog(
      context: context,
      builder: (context) => Center(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Material(
              color: Colors.transparent,
              child: GlassCard(
                borderRadius: AppRadius.lg,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Add POI Reminder',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        fontFamily: 'SpaceGrotesk',
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    DestinationSearch(
                      onPlaceSelected: (lat, lng, name) {
                        Navigator.pop(context);
                        _showConfigDialog(lat, lng, name);
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showConfigDialog(double lat, double lng, String name) {
    double radius = 300.0;
    String reminderType = 'chime';
    bool isRecurring = false;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDlgState) => AlertDialog(
          backgroundColor: AppColors.darkSurface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            side: BorderSide(color: Colors.white.withAlpha(20)),
          ),
          title: Text(
            'Configure Reminder',
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontFamily: 'SpaceGrotesk',
              fontWeight: FontWeight.w700,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white70, fontSize: 13),
              ),
              const SizedBox(height: 16),
              // Radius Slider
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Trigger Radius',
                      style: TextStyle(color: Colors.white70, fontSize: 13)),
                  Text('${radius.toInt()} m',
                      style: const TextStyle(
                          color: AppColors.accentSecondary,
                          fontWeight: FontWeight.bold)),
                ],
              ),
              Slider(
                value: radius,
                min: 200,
                max: 1000,
                divisions: 8,
                activeColor: AppColors.accentPrimary,
                onChanged: (v) => setDlgState(() => radius = v),
              ),
              const SizedBox(height: 12),
              // Reminder Type
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Notification Type',
                      style: TextStyle(color: Colors.white70, fontSize: 13)),
                  DropdownButton<String>(
                    dropdownColor: AppColors.darkSurface,
                    value: reminderType,
                    style: const TextStyle(color: Colors.white),
                    items: const [
                      DropdownMenuItem(value: 'chime', child: Text('Chime')),
                      DropdownMenuItem(value: 'voice', child: Text('Voice')),
                      DropdownMenuItem(value: 'vibrate', child: Text('Vibrate Only')),
                    ],
                    onChanged: (v) {
                      if (v != null) setDlgState(() => reminderType = v);
                    },
                  ),
                ],
              ),
              const SizedBox(height: 12),
              // Recurring
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Recurring Reminder',
                    style: TextStyle(color: Colors.white70, fontSize: 13)),
                value: isRecurring,
                activeColor: AppColors.accentPrimary,
                onChanged: (v) => setDlgState(() => isRecurring = v ?? false),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel', style: TextStyle(color: Colors.white54)),
            ),
            TextButton(
              onPressed: () async {
                final poi = PoiReminder(
                  name: name,
                  lat: lat,
                  lng: lng,
                  triggerRadiusM: radius,
                  reminderType: reminderType,
                  isRecurring: isRecurring,
                  createdAt: DateTime.now(),
                );
                await DatabaseService.instance.insertPoiReminder(poi);
                Navigator.pop(context);
                _loadReminders();
              },
              child: const Text('Save', style: TextStyle(color: AppColors.accentSecondary)),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(gradient: AppColors.backgroundGradient(context)),
        child: SafeArea(
          child: Column(
            children: [
              // ── Header ──────────────────────────────
              Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                          child: Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: AppColors.glassFill,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: AppColors.glassBorder),
                            ),
                            child: const Icon(Icons.arrow_back_rounded,
                                color: AppColors.textPrimary, size: 22),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    const Text(
                      'POI Reminders',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        fontFamily: 'SpaceGrotesk',
                        letterSpacing: -0.5,
                      ),
                    ),
                  ],
                ),
              ),

              // ── Reminders List ───────────────────────
              Expanded(
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : _reminders.isEmpty
                        ? const Center(
                            child: Text(
                              'No geofence reminders set.\nTap "+" to add one.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: Colors.white38, height: 1.5),
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.all(AppSpacing.md),
                            itemCount: _reminders.length,
                            separatorBuilder: (context, index) =>
                                const SizedBox(height: 12),
                            itemBuilder: (context, index) {
                              final poi = _reminders[index];
                              return GlassCard(
                                padding: const EdgeInsets.all(16),
                                child: Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        color: AppColors.accentPrimary.withAlpha(30),
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(
                                        poi.reminderType == 'vibrate'
                                            ? Icons.vibration_rounded
                                            : poi.reminderType == 'voice'
                                                ? Icons.record_voice_over_rounded
                                                : Icons.notifications_active_rounded,
                                        color: AppColors.accentSecondary,
                                        size: 20,
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            poi.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 15,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            'Radius: ${poi.triggerRadiusM.toInt()}m | Type: ${poi.reminderType}',
                                            style: TextStyle(
                                              color: Colors.white.withAlpha(120),
                                              fontSize: 12,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    // Active switch
                                    Switch(
                                      value: poi.isActive,
                                      activeColor: AppColors.accentSecondary,
                                      onChanged: (v) => _toggleActive(poi),
                                    ),
                                    // Delete
                                    IconButton(
                                      icon: const Icon(Icons.delete_outline_rounded,
                                          color: AppColors.danger, size: 20),
                                      onPressed: () => _deleteReminder(poi.id!),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
              ),

              // ── Add Button ───────────────────────────
              Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: GlassButton(
                  label: 'Add POI Reminder',
                  icon: Icons.add_location_alt_rounded,
                  onPressed: _showAddReminderDialog,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
