import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/settings_provider.dart';
import '../utils/constants.dart';
import '../utils/permissions.dart';

/// 3-slide glassmorphic onboarding with contextual permission requests.
/// Shown only on first launch. Checks SharedPreferences for 'onboarding_complete'.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen>
    with TickerProviderStateMixin {
  final PageController _pageController = PageController();
  int _currentPage = 0;
  bool _locationGranted = false;
  bool _notificationGranted = false;
  bool _isRequesting = false;

  late AnimationController _floatController;
  late AnimationController _fadeController;
  late Animation<double> _floatAnim;

  static const int _totalPages = 3;

  @override
  void initState() {
    super.initState();
    _floatController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3000),
    )..repeat(reverse: true);

    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    )..forward();

    _floatAnim = Tween<double>(begin: -8, end: 8).animate(
      CurvedAnimation(parent: _floatController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _pageController.dispose();
    _floatController.dispose();
    _fadeController.dispose();
    super.dispose();
  }

  void _nextPage() {
    if (_currentPage < _totalPages - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeOutCubic,
      );
    }
  }

  Future<void> _requestLocation() async {
    setState(() => _isRequesting = true);
    final granted = await AppPermissions.requestLocationPermissions();
    setState(() {
      _locationGranted = granted;
      _isRequesting = false;
    });
    if (granted) {
      await Future.delayed(const Duration(milliseconds: 400));
      _nextPage();
    }
  }

  Future<void> _requestNotification() async {
    setState(() => _isRequesting = true);
    final granted = await AppPermissions.requestNotificationPermission();
    setState(() {
      _notificationGranted = granted;
      _isRequesting = false;
    });
    if (granted) {
      await Future.delayed(const Duration(milliseconds: 400));
      _finishOnboarding();
    }
  }

  void _finishOnboarding() {
    ref.read(settingsProvider.notifier).setOnboardingComplete(true);
    Navigator.pushReplacementNamed(context, '/');
  }

  void _skip() => _finishOnboarding();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              const Color(0xFF0A0E21),
              const Color(0xFF1A1A2E),
              const Color(0xFF16213E),
            ],
          ),
        ),
        child: SafeArea(
          child: FadeTransition(
            opacity: _fadeController,
            child: Column(
              children: [
                // ── Skip button ─────────────────────────────────────────
                Align(
                  alignment: Alignment.centerRight,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(0, 12, AppSpacing.md, 0),
                    child: TextButton(
                      onPressed: _skip,
                      child: Text(
                        'Skip',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                ),

                // ── Pages ───────────────────────────────────────────────
                Expanded(
                  child: PageView(
                    controller: _pageController,
                    onPageChanged: (i) => setState(() => _currentPage = i),
                    physics: const NeverScrollableScrollPhysics(),
                    children: [
                      _WelcomePage(floatAnim: _floatAnim),
                      _LocationPage(
                        floatAnim: _floatAnim,
                        granted: _locationGranted,
                        isRequesting: _isRequesting,
                        onAllow: _requestLocation,
                        onSkip: _nextPage,
                      ),
                      _NotificationPage(
                        floatAnim: _floatAnim,
                        granted: _notificationGranted,
                        isRequesting: _isRequesting,
                        onAllow: _requestNotification,
                        onSkip: _finishOnboarding,
                      ),
                    ],
                  ),
                ),

                // ── Page Indicator + Next ────────────────────────────────
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                      AppSpacing.xl, 0, AppSpacing.xl, AppSpacing.lg),
                  child: Column(
                    children: [
                      // Dots
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(_totalPages, (i) {
                          return AnimatedContainer(
                            duration: const Duration(milliseconds: 300),
                            margin: const EdgeInsets.symmetric(horizontal: 4),
                            width: _currentPage == i ? 24 : 8,
                            height: 8,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(4),
                              color: _currentPage == i
                                  ? AppColors.accentPrimary
                                  : Colors.white.withValues(alpha: 0.2),
                            ),
                          );
                        }),
                      ),

                      if (_currentPage == 0) ...[
                        const SizedBox(height: AppSpacing.lg),
                        // Get Started button on page 0
                        _GlassActionButton(
                          label: 'Get Started',
                          icon: Icons.arrow_forward_rounded,
                          onTap: _nextPage,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// PAGE 1: Welcome
// ─────────────────────────────────────────────────────────────────────────────
class _WelcomePage extends StatelessWidget {
  final Animation<double> floatAnim;
  const _WelcomePage({required this.floatAnim});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Floating icon
          AnimatedBuilder(
            animation: floatAnim,
            builder: (_, __) => Transform.translate(
              offset: Offset(0, floatAnim.value),
              child: _IconContainer(
                child: const Icon(Icons.alarm_on_rounded,
                    color: AppColors.accentPrimary, size: 64),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xxl),
          const Text(
            'Never Miss\nYour Stop',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 38,
              fontWeight: FontWeight.w800,
              letterSpacing: -1,
              height: 1.1,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Sleep on the bus. Sleep on the train.\n'
            'NapNav wakes you up before you arrive.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 16,
              height: 1.6,
            ),
          ),
          const SizedBox(height: AppSpacing.xxl),
          // Feature chips row
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            alignment: WrapAlignment.center,
            children: const [
              _FeatureChip(icon: Icons.gps_fixed_rounded, label: 'GPS Tracking'),
              _FeatureChip(icon: Icons.fingerprint_rounded, label: 'Biometric'),
              _FeatureChip(icon: Icons.route_rounded, label: 'Multi-Stop'),
              _FeatureChip(icon: Icons.bluetooth_rounded, label: 'Anti-Loss'),
            ],
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// PAGE 2: Location Permission
// ─────────────────────────────────────────────────────────────────────────────
class _LocationPage extends StatelessWidget {
  final Animation<double> floatAnim;
  final bool granted;
  final bool isRequesting;
  final VoidCallback onAllow;
  final VoidCallback onSkip;

  const _LocationPage({
    required this.floatAnim,
    required this.granted,
    required this.isRequesting,
    required this.onAllow,
    required this.onSkip,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AnimatedBuilder(
            animation: floatAnim,
            builder: (_, __) => Transform.translate(
              offset: Offset(0, floatAnim.value),
              child: _IconContainer(
                color: AppColors.accentSecondary.withValues(alpha: 0.15),
                borderColor: AppColors.accentSecondary.withValues(alpha: 0.4),
                child: const Icon(Icons.location_on_rounded,
                    color: AppColors.accentSecondary, size: 64),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xxl),
          const Text(
            'Location Access',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 32,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'NapNav needs your location to calculate\n'
            'how far you are from your destination\n'
            'and wake you at the right moment.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 15,
              height: 1.6,
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          // Info card
          _InfoCard(
            icon: Icons.shield_rounded,
            color: AppColors.success,
            text:
                'Location is only used while the app is active. '
                'It is never shared with third parties.',
          ),
          const SizedBox(height: AppSpacing.xl),
          if (granted)
            _GrantedBadge(label: 'Location Granted')
          else
            Column(
              children: [
                _GlassActionButton(
                  label: 'Allow Location',
                  icon: Icons.location_on_rounded,
                  isLoading: isRequesting,
                  onTap: onAllow,
                ),
                const SizedBox(height: AppSpacing.sm),
                TextButton(
                  onPressed: onSkip,
                  child: Text(
                    'Skip for now',
                    style: TextStyle(
                      color: AppColors.textTertiary,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// PAGE 3: Notification Permission
// ─────────────────────────────────────────────────────────────────────────────
class _NotificationPage extends StatelessWidget {
  final Animation<double> floatAnim;
  final bool granted;
  final bool isRequesting;
  final VoidCallback onAllow;
  final VoidCallback onSkip;

  const _NotificationPage({
    required this.floatAnim,
    required this.granted,
    required this.isRequesting,
    required this.onAllow,
    required this.onSkip,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AnimatedBuilder(
            animation: floatAnim,
            builder: (_, __) => Transform.translate(
              offset: Offset(0, floatAnim.value),
              child: _IconContainer(
                color: AppColors.warning.withValues(alpha: 0.15),
                borderColor: AppColors.warning.withValues(alpha: 0.4),
                child: const Icon(Icons.notifications_active_rounded,
                    color: AppColors.warning, size: 64),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xxl),
          const Text(
            'Stay Alerted',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 32,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Allow notifications so NapNav can show\n'
            'your live distance in the status bar\n'
            'while you sleep on transit.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 15,
              height: 1.6,
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          _InfoCard(
            icon: Icons.do_not_disturb_off_rounded,
            color: AppColors.danger,
            text:
                'The alarm overrides Silent mode and Do Not Disturb '
                'to make sure you always wake up.',
          ),
          const SizedBox(height: AppSpacing.xl),
          if (granted)
            _GrantedBadge(label: 'Notifications Granted')
          else
            Column(
              children: [
                _GlassActionButton(
                  label: 'Allow Notifications',
                  icon: Icons.notifications_rounded,
                  isLoading: isRequesting,
                  onTap: onAllow,
                ),
                const SizedBox(height: AppSpacing.sm),
                TextButton(
                  onPressed: onSkip,
                  child: Text(
                    'Skip for now',
                    style: TextStyle(
                      color: AppColors.textTertiary,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Shared mini-widgets
// ─────────────────────────────────────────────────────────────────────────────

class _IconContainer extends StatelessWidget {
  final Widget child;
  final Color? color;
  final Color? borderColor;

  const _IconContainer({
    required this.child,
    this.color,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(40),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: Container(
          width: 140,
          height: 140,
          decoration: BoxDecoration(
            color: color ?? AppColors.accentPrimary.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(40),
            border: Border.all(
              color: borderColor ?? AppColors.accentPrimary.withValues(alpha: 0.4),
              width: 1.5,
            ),
          ),
          child: Center(child: child),
        ),
      ),
    );
  }
}

class _FeatureChip extends StatelessWidget {
  final IconData icon;
  final String label;

  const _FeatureChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.pill),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md, vertical: AppSpacing.sm),
          decoration: BoxDecoration(
            color: AppColors.glassFill,
            borderRadius: BorderRadius.circular(AppRadius.pill),
            border: Border.all(color: AppColors.glassBorder),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: AppColors.accentPrimary, size: 14),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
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

class _InfoCard extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String text;

  const _InfoCard({required this.icon, required this.color, required this.text});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: color.withValues(alpha: 0.25)),
          ),
          child: Row(
            children: [
              Icon(icon, color: color, size: 20),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  text,
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                    height: 1.5,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GlassActionButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool isLoading;

  const _GlassActionButton({
    required this.label,
    required this.icon,
    required this.onTap,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: isLoading ? null : onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.pill),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Container(
            width: double.infinity,
            height: 56,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  AppColors.accentPrimary.withValues(alpha: 0.85),
                  AppColors.accentPrimary.withValues(alpha: 0.55),
                ],
              ),
              borderRadius: BorderRadius.circular(AppRadius.pill),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.2),
              ),
              boxShadow: [
                BoxShadow(
                  color: AppColors.accentPrimary.withValues(alpha: 0.4),
                  blurRadius: 20,
                  spreadRadius: 2,
                ),
              ],
            ),
            child: Center(
              child: isLoading
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                          strokeWidth: 2.5, color: Colors.white),
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(icon, color: Colors.white, size: 20),
                        const SizedBox(width: AppSpacing.sm),
                        Text(
                          label,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.3,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GrantedBadge extends StatelessWidget {
  final String label;
  const _GrantedBadge({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg, vertical: AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.success.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: AppColors.success.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.check_circle_rounded,
              color: AppColors.success, size: 18),
          const SizedBox(width: AppSpacing.sm),
          Text(
            label,
            style: const TextStyle(
              color: AppColors.success,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
