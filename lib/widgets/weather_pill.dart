import 'dart:convert';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../utils/constants.dart';

/// Top-left floating glass pill — shows weather icon + temperature.
/// Dark mode : cloudy_snowing icon, black/30 fill, white/20 border, white text
/// Light mode: wb_sunny icon,      white/40 fill, white/50 border, dark text
///
/// Shape: fully rounded pill (BorderRadius.circular(AppRadius.pill))
/// Animation: subtle 2-second breathing scale+opacity loop
/// Integrates with Open-Meteo API to fetch weather based on current location.
class WeatherPill extends StatefulWidget {
  final String temperature;
  final IconData icon;
  final double? latitude;
  final double? longitude;

  const WeatherPill({
    super.key,
    required this.temperature,
    required this.icon,
    this.latitude,
    this.longitude,
  });

  @override
  State<WeatherPill> createState() => _WeatherPillState();
}

class _WeatherPillState extends State<WeatherPill>
    with SingleTickerProviderStateMixin {
  late AnimationController _breathe;
  late Animation<double> _scaleAnim;

  String? _fetchedTemp;
  int? _weatherCode;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _breathe = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..repeat(reverse: true);
    _scaleAnim = Tween<double>(begin: 0.985, end: 1.015).animate(
      CurvedAnimation(parent: _breathe, curve: Curves.easeInOut),
    );

    if (widget.latitude != null && widget.longitude != null) {
      _fetchWeather();
    }
  }

  @override
  void didUpdateWidget(WeatherPill oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((widget.latitude != oldWidget.latitude ||
            widget.longitude != oldWidget.longitude) &&
        widget.latitude != null &&
        widget.longitude != null) {
      _fetchWeather();
    }
  }

  @override
  void dispose() {
    _breathe.dispose();
    super.dispose();
  }

  Future<void> _fetchWeather() async {
    if (widget.latitude == null || widget.longitude == null) return;
    if (_isLoading) return;

    setState(() => _isLoading = true);

    try {
      final url = Uri.parse(
          'https://api.open-meteo.com/v1/forecast?latitude=${widget.latitude}&longitude=${widget.longitude}&current=temperature_2m,weather_code');
      final response = await http.get(url).timeout(const Duration(seconds: 5));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final current = data['current'];
        if (current != null) {
          final tempVal = current['temperature_2m'];
          final codeVal = current['weather_code'];
          if (mounted) {
            setState(() {
              _fetchedTemp = '${tempVal.round()}°C';
              _weatherCode = codeVal as int?;
              _isLoading = false;
            });
          }
          return;
        }
      }
    } catch (e) {
      debugPrint('⚠️ Error fetching weather: $e');
    }

    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  IconData _getIconForWeatherCode(int? code, bool isDark) {
    if (code == null) {
      return isDark ? Icons.cloudy_snowing : Icons.wb_sunny_rounded;
    }
    // Open-Meteo weather codes
    if (code == 0) return Icons.wb_sunny_rounded;
    if (code >= 1 && code <= 3) return Icons.cloud_queue_rounded;
    if (code == 45 || code == 48) return Icons.filter_drama_rounded; // Fog
    if (code >= 51 && code <= 55) return Icons.grain_rounded; // Drizzle
    if (code >= 61 && code <= 65) return Icons.cloudy_snowing; // Rain
    if (code >= 71 && code <= 75) return Icons.ac_unit_rounded; // Snow
    if (code >= 80 && code <= 82) return Icons.beach_access_rounded; // Rain showers
    if (code >= 95) return Icons.thunderstorm_rounded;
    return isDark ? Icons.cloudy_snowing : Icons.wb_sunny_rounded;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final Color fillColor = isDark
        ? const Color(0x4D000000)   // black 30%
        : const Color(0x66FFFFFF);  // white 40%

    final Color borderColor = isDark
        ? const Color(0x33FFFFFF)   // white 20%
        : const Color(0x80FFFFFF);  // white 50%

    final Color textColor = isDark
        ? Colors.white
        : AppColors.lightOnBackground;

    final IconData weatherIcon = _getIconForWeatherCode(_weatherCode, isDark);
    final String tempDisplay = _fetchedTemp ?? widget.temperature;

    return AnimatedBuilder(
      animation: _scaleAnim,
      builder: (context, child) => Transform.scale(
        scale: _scaleAnim.value,
        child: child,
      ),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.pill),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.28 : 0.10),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.pill),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 25, sigmaY: 25),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: isDark
                      ? [
                          const Color(0x14FFFFFF),
                          fillColor,
                        ]
                      : [
                          const Color(0xB3FFFFFF),
                          fillColor,
                        ],
                  stops: const [0.0, 0.45],
                ),
                borderRadius: BorderRadius.circular(AppRadius.pill),
                border: Border.all(color: borderColor, width: 1.0),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    weatherIcon,
                    color: AppColors.accentSecondary,
                    size: 24,
                  ),
                  const SizedBox(width: 10),
                  if (_isLoading && _fetchedTemp == null)
                    const SizedBox(
                      width: 12,
                      height: 12,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.accentSecondary,
                      ),
                    )
                  else
                    Text(
                      tempDisplay,
                      style: TextStyle(
                        color: textColor,
                        fontSize: 18,
                        fontWeight: FontWeight.w500,
                        fontFamily: 'SpaceGrotesk',
                        height: 1.0,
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
