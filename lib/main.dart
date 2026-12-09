import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:workmanager/workmanager.dart';
import 'screens/home_screen.dart';
import 'screens/tracking_screen.dart';
import 'screens/alarm_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/saved_routes_screen.dart';
import 'screens/poi_reminders_screen.dart';
import 'screens/route_learning_screen.dart';
import 'services/tone_generator.dart';
import 'services/database_service.dart';
import 'services/maintenance_worker.dart';
import 'services/cloud_sync_service.dart';
import 'utils/constants.dart';
import 'package:flutter/foundation.dart';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'services/traffic_service.dart';

// ── WorkManager Callback (runs in isolate when app is killed) ──────────
@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    switch (task) {
      case 'napnav-monthly-backup':
        // 1. Compact database
        await MaintenanceWorker.runMaintenance();
        // 2. Prune old traffic alerts (>90 days)
        await MaintenanceWorker.pruneOldAlerts();
        // 3. Upload encrypted backup to cloud
        await CloudSyncService.performBackup();
        return true;

      case 'napnav-morning-check':
        try {
          final now = DateTime.now();
          final dayOfWeek = now.weekday; // 1 = Monday, 7 = Sunday
          final paths = await DatabaseService.instance.fetchPathsForDay(dayOfWeek);

          if (paths.isEmpty) {
            debugPrint('🌅 No active daily paths for today ($dayOfWeek)');
            return true;
          }

          final prefs = await SharedPreferences.getInstance();
          final apiKey = prefs.getString('tomtom_api_key') ?? '';

          final currentMinutes = now.hour * 60 + now.minute;
          final trafficService = TrafficService();

          for (final path in paths) {
            final departMinutes = path.typicalDepartHour * 60 + path.typicalDepartMinute;
            final diff = departMinutes - currentMinutes;

            // Trigger if typical departure is within the next 30 minutes
            if (diff >= 0 && diff <= 30) {
              final alert = await trafficService.checkTraffic(
                dailyPathId: path.id ?? 0,
                originLat: path.originLat,
                originLng: path.originLng,
                destLat: path.destLat,
                destLng: path.destLng,
                apiKey: apiKey,
              );

              if (alert.delayMinutes > 2.0) {
                // Store in database
                await DatabaseService.instance.insertTrafficAlert(alert);

                // Show background notification
                final flnp = FlutterLocalNotificationsPlugin();
                await flnp.initialize(
                  const InitializationSettings(
                    android: AndroidInitializationSettings('@mipmap/ic_launcher'),
                    iOS: DarwinInitializationSettings(),
                  ),
                );

                await flnp.show(
                  100 + (path.id ?? 0),
                  'Traffic Alert: ${path.routeName}',
                  'Congestion is ${alert.congestionLevel}. Expected delay: ${alert.delayLabel}.',
                  const NotificationDetails(
                    android: AndroidNotificationDetails(
                      'napnav_traffic_channel',
                      'Traffic Alerts',
                      channelDescription: 'Commute delay warnings',
                      importance: Importance.high,
                      priority: Priority.high,
                    ),
                    iOS: DarwinNotificationDetails(),
                  ),
                );
              }
            }
          }
        } catch (e) {
          debugPrint('⚠️ Morning check error: $e');
        }
        return true;

      default:
        return true;
    }
  });
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize timezones for exact notification alarms
  tz.initializeTimeZones();

  // ── System UI chrome ────────────────────────────────────────────────────
  if (!kIsWeb) {
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarDividerColor: Colors.transparent,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
    );

    // Enable edge-to-edge rendering so content draws behind system chrome
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

    // ── Pre-cache alarm tones (non-blocking) ────────────────────────────
    ToneGenerator.generateAllTones().catchError(
      (e) => debugPrint('⚠️ Tone pre-cache error: $e'),
    );

    // ── Initialize Encrypted Database ───────────────────────────────────
    try {
      await DatabaseService.instance.database;
      debugPrint('🔐 Encrypted database initialized (SQLCipher AES-256)');
    } catch (e) {
      debugPrint('⚠️ Database init error: $e');
    }

    // ── Initialize WorkManager (background tasks) ───────────────────────
    try {
      await Workmanager().initialize(callbackDispatcher, isInDebugMode: kDebugMode);

      // Monthly cloud backup: runs when charging + Wi-Fi
      await Workmanager().registerPeriodicTask(
        'napnav-monthly-backup',
        'napnav-monthly-backup',
        frequency: const Duration(days: 30),
        constraints: Constraints(
          networkType: NetworkType.unmetered,
          requiresCharging: true,
          requiresBatteryNotLow: true,
        ),
        existingWorkPolicy: ExistingWorkPolicy.keep,
        backoffPolicy: BackoffPolicy.exponential,
      );

      // Morning route check: runs every 15 min (WorkManager minimum)
      // The task itself checks if departure is within 30 min window
      await Workmanager().registerPeriodicTask(
        'napnav-morning-check',
        'napnav-morning-check',
        frequency: const Duration(minutes: 15),
        constraints: Constraints(
          networkType: NetworkType.connected,
          requiresBatteryNotLow: true,
        ),
        existingWorkPolicy: ExistingWorkPolicy.keep,
      );

      debugPrint('⏰ WorkManager tasks registered');
    } catch (e) {
      debugPrint('⚠️ WorkManager init error: $e');
    }
  }

  // ── Check onboarding state ──────────────────────────────────────────────
  final prefs = await SharedPreferences.getInstance();
  final onboardingDone = prefs.getBool('onboarding_complete') ?? false;

  runApp(
    ProviderScope(
      child: NapnavApp(showOnboarding: !onboardingDone),
    ),
  );
}

// ─────────────────────────────────────────────────────────────────────────────
// Headline text theme — Space Grotesk for all headline/title/display styles
// Body text theme    — Manrope as the base (all other text styles)
// ─────────────────────────────────────────────────────────────────────────────
TextTheme _buildTextTheme(TextTheme base) {
  final manropeBase = GoogleFonts.manropeTextTheme(base);
  return manropeBase.copyWith(
    displayLarge:  GoogleFonts.spaceGrotesk(textStyle: manropeBase.displayLarge,  fontWeight: FontWeight.w700),
    displayMedium: GoogleFonts.spaceGrotesk(textStyle: manropeBase.displayMedium, fontWeight: FontWeight.w700),
    displaySmall:  GoogleFonts.spaceGrotesk(textStyle: manropeBase.displaySmall,  fontWeight: FontWeight.w600),
    headlineLarge: GoogleFonts.spaceGrotesk(textStyle: manropeBase.headlineLarge, fontWeight: FontWeight.w600),
    headlineMedium:GoogleFonts.spaceGrotesk(textStyle: manropeBase.headlineMedium,fontWeight: FontWeight.w600),
    headlineSmall: GoogleFonts.spaceGrotesk(textStyle: manropeBase.headlineSmall, fontWeight: FontWeight.w500),
    titleLarge:    GoogleFonts.spaceGrotesk(textStyle: manropeBase.titleLarge,    fontWeight: FontWeight.w500),
    titleMedium:   GoogleFonts.spaceGrotesk(textStyle: manropeBase.titleMedium,   fontWeight: FontWeight.w500),
  );
}

class NapnavApp extends StatelessWidget {
  final bool showOnboarding;
  const NapnavApp({super.key, required this.showOnboarding});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'NapNav',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.system,

      // ── Day Theme — Luminous Tech Light ──────────────────────────────────
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        scaffoldBackgroundColor: AppColors.lightBackground,
        colorScheme: const ColorScheme.light(
          primary:   AppColors.lightPrimary,
          secondary: AppColors.lightSecondary,
          tertiary:  AppColors.lightTertiary,
          surface:   AppColors.lightSurface,
          error:     AppColors.danger,
          onPrimary: Colors.white,
          onSecondary: Colors.white,
          onSurface: AppColors.lightOnBackground,
          onBackground: AppColors.lightOnBackground,
        ),
        textTheme: _buildTextTheme(ThemeData.light().textTheme),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.transparent,
          elevation: 0,
          systemOverlayStyle: SystemUiOverlayStyle.dark,
        ),
        snackBarTheme: SnackBarThemeData(
          backgroundColor: Colors.white,
          contentTextStyle: TextStyle(
            color: AppColors.lightOnBackground,
            fontFamily: 'Manrope',
          ),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          behavior: SnackBarBehavior.floating,
        ),
      ),

      // ── Night Theme — Luminous Tech Dark ─────────────────────────────────
      darkTheme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: AppColors.darkBackground,
        colorScheme: const ColorScheme.dark(
          primary:    AppColors.accentPrimary,
          secondary:  AppColors.accentSecondary,
          tertiary:   AppColors.accentTertiary,
          surface:    AppColors.darkSurface,
          error:      AppColors.danger,
          onPrimary:  Colors.white,
          onSecondary: Colors.white,
          onSurface:  AppColors.darkOnBackground,
          onBackground: AppColors.darkOnBackground,
        ),
        textTheme: _buildTextTheme(ThemeData.dark().textTheme),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.transparent,
          elevation: 0,
          systemOverlayStyle: SystemUiOverlayStyle.light,
        ),
        snackBarTheme: SnackBarThemeData(
          backgroundColor: const Color(0xFF16213E),
          contentTextStyle: const TextStyle(
            color: AppColors.textPrimary,
            fontFamily: 'Manrope',
          ),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          behavior: SnackBarBehavior.floating,
        ),
      ),

      // ── Routes ────────────────────────────────────────────────────────────
      initialRoute: showOnboarding ? '/onboarding' : '/',
      routes: {
        '/onboarding':   (context) => const OnboardingScreen(),
        '/':             (context) => const HomeScreen(),
        '/tracking':     (context) => const TrackingScreen(),
        '/alarm':        (context) => const AlarmScreen(),
        '/settings':     (context) => const SettingsScreen(),
        '/saved-routes': (context) => const SavedRoutesScreen(),
        '/poi-reminders':(context) => const PoiRemindersScreen(),
        '/route-learning':(context) => const RouteLearningScreen(),
      },
    );
  }
}
