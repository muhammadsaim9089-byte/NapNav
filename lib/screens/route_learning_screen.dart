import 'dart:ui';
import 'package:flutter/material.dart';
import '../models/daily_path_model.dart';
import '../services/database_service.dart';
import '../widgets/glass_card.dart';
import '../utils/constants.dart';

class RouteLearningScreen extends StatefulWidget {
  const RouteLearningScreen({super.key});

  @override
  State<RouteLearningScreen> createState() => _RouteLearningScreenState();
}

class _RouteLearningScreenState extends State<RouteLearningScreen> {
  List<DailyPath> _paths = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadPaths();
  }

  Future<void> _loadPaths() async {
    setState(() => _isLoading = true);
    try {
      final list = await DatabaseService.instance.fetchAllDailyPaths();
      setState(() {
        _paths = list;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('Error loading learned paths: $e');
      setState(() => _isLoading = false);
    }
  }

  Future<void> _deletePath(int id) async {
    try {
      await DatabaseService.instance.deleteDailyPath(id);
      _loadPaths();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Commute pattern deleted')),
        );
      }
    } catch (e) {
      debugPrint('Error deleting learned path: $e');
    }
  }

  Future<void> _toggleActive(DailyPath path) async {
    try {
      await DatabaseService.instance.toggleDailyPath(path.id!, !path.isActive);
      _loadPaths();
    } catch (e) {
      debugPrint('Error toggling path state: $e');
    }
  }

  String _formatTime(int hour, int minute) {
    final hr = hour % 12 == 0 ? 12 : hour % 12;
    final period = hour < 12 ? 'AM' : 'PM';
    final min = minute.toString().padLeft(2, '0');
    return '$hr:$min $period';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: AppColors.backgroundGradient(context),
        ),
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
                            child: const Icon(
                              Icons.arrow_back_rounded,
                              color: AppColors.textPrimary,
                              size: 22,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    const Text(
                      'Commute Intelligence',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        fontFamily: 'SpaceGrotesk',
                        letterSpacing: -0.5,
                      ),
                    ),
                  ],
                ),
              ),

              // ── Description Card ─────────────────────
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                child: GlassCard(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppColors.accentSecondary.withAlpha(25),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.psychology_rounded,
                          color: AppColors.accentSecondary,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text(
                          'NapNav automatically clusters your routine travel times to check morning traffic delays before you depart.',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),

              // ── Learned Commutes List ─────────────────
              Expanded(
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : _paths.isEmpty
                        ? const Center(
                            child: Text(
                              'No commute patterns learned yet.\nSuccessfully complete a few trips to train the engine.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Colors.white38,
                                fontSize: 13,
                                height: 1.5,
                              ),
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.all(AppSpacing.md),
                            itemCount: _paths.length,
                            separatorBuilder: (context, index) =>
                                const SizedBox(height: 12),
                            itemBuilder: (context, index) {
                              final path = _paths[index];
                              return GlassCard(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.all(8),
                                          decoration: BoxDecoration(
                                            color: AppColors.accentPrimary
                                                .withAlpha(30),
                                            shape: BoxShape.circle,
                                          ),
                                          child: const Icon(
                                            Icons.commute_rounded,
                                            color: AppColors.accentSecondary,
                                            size: 18,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                path.routeName,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 15,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                '${path.dayLabel} • Clustered Pattern',
                                                style: TextStyle(
                                                  color: Colors.white
                                                      .withAlpha(120),
                                                  fontSize: 12,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        Switch(
                                          value: path.isActive,
                                          activeColor:
                                              AppColors.accentSecondary,
                                          onChanged: (v) => _toggleActive(path),
                                        ),
                                      ],
                                    ),
                                    const Divider(
                                      color: Colors.white12,
                                      height: 20,
                                      thickness: 1,
                                    ),
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        _buildStatColumn(
                                          label: 'DEP / ARR',
                                          value:
                                              '${_formatTime(path.typicalDepartHour, path.typicalDepartMinute)} - ${_formatTime(path.typicalArriveHour, path.typicalArriveMinute)}',
                                        ),
                                        _buildStatColumn(
                                          label: 'AVG DURATION',
                                          value: path.avgDurationMin != null
                                              ? '${path.avgDurationMin!.toStringAsFixed(1)}m'
                                              : '--',
                                        ),
                                        _buildStatColumn(
                                          label: 'TRIPS',
                                          value: '${path.tripCount}',
                                        ),
                                        IconButton(
                                          icon: const Icon(
                                            Icons.delete_outline_rounded,
                                            color: AppColors.danger,
                                            size: 20,
                                          ),
                                          onPressed: () =>
                                              _deletePath(path.id!),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatColumn({required String label, required String value}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withAlpha(90),
            fontSize: 9,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}
