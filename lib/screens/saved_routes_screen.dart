import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../utils/constants.dart';
import '../providers/saved_routes_provider.dart';
import '../providers/trip_provider.dart';
import '../widgets/glass_card.dart';
import '../widgets/glass_button.dart';
import '../widgets/liquid_animated_builder.dart';

class SavedRoutesScreen extends ConsumerStatefulWidget {
  const SavedRoutesScreen({super.key});

  @override
  ConsumerState<SavedRoutesScreen> createState() => _SavedRoutesScreenState();
}

class _SavedRoutesScreenState extends ConsumerState<SavedRoutesScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _fadeController;
  late Animation<double> _fadeAnim;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 600));
    _fadeAnim = CurvedAnimation(
        parent: _fadeController, curve: Curves.easeOutCubic);
    _fadeController.forward();
  }

  @override
  void dispose() {
    _fadeController.dispose();
    super.dispose();
  }

  void _startRoute(int index) async {
    final route = ref.read(savedRoutesProvider).routes[index];

    // Log the usage so it bumps to the top
    if (route.id != null) {
      ref.read(savedRoutesProvider.notifier).logRouteUsage(route.id!);
    }

    // Convert to TripRoute and start
    final tripRoute = route.toTripRoute();
    ref.read(tripProvider.notifier).startTrip(tripRoute);

    // Initial distance can be 0 or calculated inside tracking screen if needed
    final firstWp = tripRoute.waypoints.first;

    // Transition to tracking directly
    Navigator.pushNamed(context, '/tracking', arguments: {
      'destLat': firstWp.lat,
      'destLng': firstWp.lng,
      'destName': firstWp.name,
      'initialDistance': -1.0, // Signal TrackingScreen to calculate from live location
    });
  }

  void _deleteRoute(int id) {
    ref.read(savedRoutesProvider.notifier).deleteRoute(id);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Route deleted')),
    );
  }

  Future<void> _renameRoute(int id, String currentName) async {
    final controller = TextEditingController(text: currentName);
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.glassFill,
        title: const Text('Rename Route', style: TextStyle(color: AppColors.textPrimary)),
        content: TextField(
          controller: controller,
          style: const TextStyle(color: AppColors.textPrimary),
          autofocus: true,
          decoration: InputDecoration(
            hintText: 'Route Name',
            hintStyle: TextStyle(color: AppColors.textTertiary),
            enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: AppColors.glassBorder)),
            focusedBorder: const UnderlineInputBorder(borderSide: BorderSide(color: AppColors.accentPrimary)),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel', style: TextStyle(color: AppColors.textSecondary)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('Save', style: TextStyle(color: AppColors.accentPrimary)),
          ),
        ],
      ),
    );

    if (result != null && result.isNotEmpty && result != currentName) {
      ref.read(savedRoutesProvider.notifier).renameRoute(id, result);
    }
  }

  String _timeAgoHelper(DateTime dateTime) {
    final diff = DateTime.now().difference(dateTime);
    if (diff.inDays > 0) return '${diff.inDays}d ago';
    if (diff.inHours > 0) return '${diff.inHours}h ago';
    if (diff.inMinutes > 0) return '${diff.inMinutes}m ago';
    return 'Just now';
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(savedRoutesProvider);

    return Scaffold(
      body: LiquidAnimatedBuilder(
        animation: _fadeController,
        builder: (context, _) => Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0xFF0F172A),
                AppColors.bgDarkStatic,
              ],
            ),
          ),
          child: SafeArea(
            bottom: false,
            child: FadeTransition(
              opacity: _fadeAnim,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ── Header ────────────────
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
                          'Saved Routes',
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.5,
                          ),
                        ),
                      ],
                    ),
                  ),

                  // ── Error Banner ────────
                  if (state.error != null)
                    Container(
                      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      decoration: BoxDecoration(
                        color: AppColors.danger.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                        border: Border.all(color: AppColors.danger.withValues(alpha: 0.3)),
                      ),
                      child: Text(
                        state.error!,
                        style: const TextStyle(color: AppColors.danger, fontSize: 13),
                      ),
                    ),

                  // ── Content ─────────────
                  Expanded(
                    child: state.isLoading && state.routes.isEmpty
                        ? const Center(
                            child: CircularProgressIndicator(color: AppColors.accentPrimary),
                          )
                        : state.routes.isEmpty
                            ? _buildEmptyState()
                            : _buildRoutesList(state.routes),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.05),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.route_rounded, size: 80, color: Colors.white24),
            ),
            const SizedBox(height: AppSpacing.lg),
            const Text(
              'No saved routes yet',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Build a route on the home screen and save it for one-tap tracking in the future.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 14,
                height: 1.4,
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            GlassButton(
              label: 'Go to Map',
              icon: Icons.map_rounded,
              onPressed: () => Navigator.pop(context),
            )
          ],
        ),
      ),
    );
  }

  Widget _buildRoutesList(List routes) {
    return ListView.builder(
      padding: const EdgeInsets.only(
        left: AppSpacing.md,
        right: AppSpacing.md,
        bottom: AppSpacing.xxl,
      ),
      itemCount: routes.length,
      itemBuilder: (context, index) {
        final route = routes[index];
        final bool isFirst = index == 0; // Most recently used
        
        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
          child: Dismissible(
            key: ValueKey(route.id),
            direction: DismissDirection.endToStart,
            background: Container(
              alignment: Alignment.centerRight,
              padding: const EdgeInsets.only(right: AppSpacing.lg),
              decoration: BoxDecoration(
                color: AppColors.danger,
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: const Icon(Icons.delete_sweep_rounded, color: Colors.white, size: 28),
            ),
            confirmDismiss: (direction) async {
              return await showDialog(
                context: context,
                builder: (BuildContext context) {
                  return AlertDialog(
                    backgroundColor: AppColors.glassFill,
                    title: const Text("Delete Route", style: TextStyle(color: AppColors.textPrimary)),
                    content: Text("Are you sure you want to delete this saved route?", style: TextStyle(color: AppColors.textSecondary)),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(false),
                        child: Text("Cancel", style: TextStyle(color: AppColors.textSecondary)),
                      ),
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(true),
                        child: const Text("Delete", style: TextStyle(color: AppColors.danger)),
                      ),
                    ],
                  );
                },
              );
            },
            onDismissed: (direction) {
              if (route.id != null) {
                _deleteRoute(route.id!);
              }
            },
            child: GestureDetector(
              onTap: () => _startRoute(index),
              onLongPress: () {
                if (route.id != null) {
                  _renameRoute(route.id!, route.name);
                }
              },
              child: GlassCard(
                padding: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Row(
                    children: [
                      // Icon/Identifier
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: isFirst 
                              ? AppColors.accentPrimary.withValues(alpha: 0.15)
                              : Colors.white.withValues(alpha: 0.05),
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                        ),
                        child: Icon(
                          isFirst ? Icons.stars_rounded : Icons.route_rounded,
                          color: isFirst ? AppColors.accentPrimary : AppColors.textSecondary,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      
                      // Info
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              route.name,
                              style: const TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                // Waypoint count
                                Icon(Icons.place_rounded, size: 12, color: AppColors.accentSecondary.withValues(alpha: 0.8)),
                                const SizedBox(width: 2),
                                Text(
                                  '${route.waypointCount} stops',
                                  style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
                                ),
                                const SizedBox(width: 8),
                                
                                // Last used
                                Icon(Icons.history_rounded, size: 12, color: AppColors.textTertiary),
                                const SizedBox(width: 2),
                                Text(
                                  _timeAgoHelper(route.lastUsedAt),
                                  style: TextStyle(color: AppColors.textTertiary, fontSize: 12),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      
                      // Start arrow
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 20),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
