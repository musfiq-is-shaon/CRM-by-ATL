import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/weather_model.dart';
import '../pages/dashboard/weather_forecast_page.dart';
import '../providers/dashboard_weather_provider.dart';
import 'loading_widget.dart';
import 'weather_mood_animation.dart';
import 'weather_palette.dart';

class DashboardWeatherBanner extends ConsumerWidget {
  const DashboardWeatherBanner({super.key});

  /// Reserved slot so loading → data never shifts cards below.
  static const double slotHeight = _CompactWeatherCard._height;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final weatherAsync = ref.watch(dashboardWeatherProvider);
    final weather = weatherAsync.asData?.value;
    final showPlaceholder = weatherAsync.isLoading && weather == null;

    if (!showPlaceholder && weather == null) {
      final failed = weatherAsync.hasError || weatherAsync.hasValue;
      if (!failed) return const SizedBox.shrink();
      return SizedBox(
        height: slotHeight,
        width: double.infinity,
        child: Material(
          color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.22),
          borderRadius: BorderRadius.circular(26),
          child: InkWell(
            onTap: () => ref.read(dashboardWeatherProvider.notifier).refresh(),
            borderRadius: BorderRadius.circular(26),
            child: Center(
              child: Text(
                'Weather unavailable · Tap to retry',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
            ),
          ),
        ),
      );
    }

    return MediaQuery.withClampedTextScaling(
      minScaleFactor: 0.85,
      maxScaleFactor: 1.15,
      child: SizedBox(
        height: slotHeight,
        width: double.infinity,
        child: showPlaceholder
            ? const ShimmerLoading(
                height: slotHeight,
                borderRadius: 26,
              )
            : _CompactWeatherCard(weather: weather!),
      ),
    );
  }
}

class _CompactWeatherCard extends StatelessWidget {
  const _CompactWeatherCard({required this.weather});

  final DashboardWeather weather;

  static const _height = 56.0;
  static const _animSize = 28.0;

  @override
  Widget build(BuildContext context) {
    final palette = WeatherPalette.resolve(weather, context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const radius = 26.0;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => WeatherForecastPage.open(context),
        borderRadius: BorderRadius.circular(radius),
        child: Ink(
          height: _height,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: palette.gradient,
            ),
            borderRadius: BorderRadius.circular(radius),
            boxShadow: [
              BoxShadow(
                color: palette.shadow.withValues(alpha: isDark ? 0.3 : 0.22),
                blurRadius: 14,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(radius),
            child: Stack(
              children: [
                // Soft highlight wash in the top-left corner for depth.
                Positioned(
                  top: -46,
                  left: -30,
                  child: Container(
                    width: 150,
                    height: 150,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          Colors.white.withValues(alpha: isDark ? 0.10 : 0.30),
                          Colors.white.withValues(alpha: 0),
                        ],
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Row(
                    children: [
                      RepaintBoundary(
                        child: WeatherMoodAnimation(
                          kind: weather.kind,
                          size: _animSize,
                          isDay: weather.isDay,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        '${weather.temperatureC.round()}°',
                        style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w600,
                          height: 1,
                          letterSpacing: -1,
                          color: palette.text,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          weather.conditionLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: palette.text,
                          ),
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        color: palette.text.withValues(alpha: 0.8),
                      ),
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
