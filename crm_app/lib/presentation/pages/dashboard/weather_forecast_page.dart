import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_page_transitions.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../../core/theme/design_tokens.dart';
import '../../../data/models/weather_model.dart';
import '../../providers/dashboard_weather_provider.dart';
import '../../widgets/crm_card.dart';
import '../../widgets/loading_widget.dart';
import '../../widgets/ops/ops.dart';
import '../../widgets/weather_mood_animation.dart';

class WeatherForecastPage extends ConsumerWidget {
  const WeatherForecastPage({super.key});

  static Future<void> open(BuildContext context) {
    return Navigator.of(context).push<void>(
      AppPageRoute<void>(builder: (_) => const WeatherForecastPage()),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final weatherAsync = ref.watch(dashboardWeatherProvider);
    final onHero = AppColors.onWash(Theme.of(context).brightness);

    Widget backButton() => IconButton(
          tooltip: 'Back',
          icon: Icon(Icons.arrow_back, color: onHero),
          onPressed: () => Navigator.pop(context),
        );

    return weatherAsync.when(
      skipLoadingOnReload: true,
      skipLoadingOnRefresh: true,
      loading: () => OpsModuleScaffold(
      atmosphere: ModuleKind.dashboard,
        title: 'Forecast',
        subtitle: 'Loading…',
        heroLeading: backButton(),
        body: const _ForecastSkeleton(),
      ),
      error: (_, _) => OpsModuleScaffold(
      atmosphere: ModuleKind.dashboard,
        title: 'Forecast',
        heroLeading: backButton(),
        body: _ErrorBody(
          onRetry: () => ref.read(dashboardWeatherProvider.notifier).refresh(),
        ),
      ),
      data: (weather) {
        if (weather == null) {
          return OpsModuleScaffold(
      atmosphere: ModuleKind.dashboard,
            title: 'Forecast',
            heroLeading: backButton(),
            body: _ErrorBody(
              onRetry: () =>
                  ref.read(dashboardWeatherProvider.notifier).refresh(),
            ),
          );
        }
        return _ForecastBody(weather: weather);
      },
    );
  }
}

class _ErrorBody extends StatelessWidget {
  const _ErrorBody({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: AppThemeColors.pagePaddingAll,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_outlined, size: 48),
            const SizedBox(height: AppSpacing.md),
            const Text('Weather unavailable'),
            const SizedBox(height: AppSpacing.sm),
            FilledButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }
}

class _ForecastSkeleton extends StatelessWidget {
  const _ForecastSkeleton();

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const NeverScrollableScrollPhysics(),
      padding: AppThemeColors.pagePaddingAll,
      children: const [
        ShimmerLoading(width: 120, height: 16),
        SizedBox(height: AppSpacing.sm),
        ShimmerCard(height: 64),
        SizedBox(height: AppSpacing.sm),
        ShimmerCard(height: 64),
        SizedBox(height: AppSpacing.sm),
        ShimmerCard(height: 64),
        SizedBox(height: AppSpacing.md),
        ShimmerLoading(width: 100, height: 16),
        SizedBox(height: AppSpacing.sm),
        ShimmerCard(height: 140),
      ],
    );
  }
}

class _ForecastBody extends ConsumerStatefulWidget {
  const _ForecastBody({required this.weather});

  final DashboardWeather weather;

  @override
  ConsumerState<_ForecastBody> createState() => _ForecastBodyState();
}

class _ForecastBodyState extends ConsumerState<_ForecastBody> {
  @override
  Widget build(BuildContext context) {
    final weather = widget.weather;
    final textSecondary = AppThemeColors.textSecondaryColor(context);
    final onHero = AppColors.onWash(Theme.of(context).brightness);

    final subtitleParts = <String>[
      weather.conditionLabel,
      if (weather.feelsLikeC != null)
        'Feels like ${weather.feelsLikeC!.round()}°',
    ];

    return OpsModuleScaffold(
      atmosphere: ModuleKind.dashboard,
      title: '${weather.temperatureC.round()}°',
      subtitle: subtitleParts.join(' · '),
      allCaps: false,
      heroLeading: IconButton(
        tooltip: 'Back',
        icon: Icon(Icons.arrow_back, color: onHero),
        onPressed: () => Navigator.pop(context),
      ),
      heroBottom: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.location_on_outlined,
                      size: 16,
                      color: onHero.withValues(alpha: 0.9),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        weather.locationLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: onHero.withValues(alpha: 0.92),
                        ),
                      ),
                    ),
                  ],
                ),
                if (weather.lastUpdated != null)
                  Padding(
                    padding: const EdgeInsets.only(left: 20, top: 2),
                    child: Text(
                      'Updated ${DateFormat.jm().format(weather.lastUpdated!)}',
                      style: TextStyle(
                        fontSize: 11,
                        color: onHero.withValues(alpha: 0.72),
                      ),
                    ),
                  ),
                if (weather.highC != null && weather.lowC != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'H:${weather.highC!.round()}° L:${weather.lowC!.round()}°',
                    style: TextStyle(
                      fontSize: 13,
                      color: onHero.withValues(alpha: 0.88),
                    ),
                  ),
                ],
              ],
            ),
          ),
          WeatherMoodAnimation(
            kind: weather.kind,
            size: 72,
            isDay: weather.isDay,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.read(dashboardWeatherProvider.notifier).refresh(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: AppThemeColors.pagePaddingAll,
          children: [
            if (weather.alerts.isNotEmpty) ...[
              _WeatherAlertCard(alert: weather.alerts.first),
              const SizedBox(height: AppSpacing.md),
            ],
            _ConditionsStrip(weather: weather),
            if (_insightAddsDetail(weather)) ...[
              const SizedBox(height: AppSpacing.md),
              _WeatherInsightCard(weather: weather),
            ],
            const SizedBox(height: AppSpacing.lg),
            Text(
              'Next hours',
              style: AppTypography.sectionTitle(context),
            ),
            const SizedBox(height: AppSpacing.sm),
            if (weather.hourly.isEmpty)
              Text(
                'Hourly forecast unavailable',
                style: TextStyle(color: textSecondary),
              )
            else
              SizedBox(
                height: 118,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: weather.hourly.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(width: AppSpacing.sm),
                  itemBuilder: (context, i) =>
                      _HourlyTile(point: weather.hourly[i]),
                ),
              ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              '${weather.daily.length}-day forecast',
              style: AppTypography.sectionTitle(context),
            ),
            const SizedBox(height: AppSpacing.sm),
            if (weather.daily.isEmpty)
              Text(
                'Daily forecast unavailable',
                style: TextStyle(color: textSecondary),
              )
            else
              CRMCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    for (var i = 0; i < weather.daily.length; i++) ...[
                      if (i > 0) const Divider(height: 1),
                      _DailyRow(point: weather.daily[i]),
                    ],
                  ],
                ),
              ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              'Powered by ${weather.dataSourceLabel ?? 'WeatherAPI.com'}',
              style: TextStyle(fontSize: 11, color: textSecondary),
            ),
            const SizedBox(height: AppSpacing.xl),
          ],
        ),
      ),
    );
  }
}

/// True when [DashboardWeather.smartSummary] adds something the hero
/// condition line does not already say.
bool _insightAddsDetail(DashboardWeather weather) {
  final summary = weather.smartSummary.trim().toLowerCase();
  if (summary.isEmpty) return false;
  if (summary == 'current conditions near you' ||
      summary == 'tonight near you') {
    return false;
  }
  final condition = weather.conditionLabel.trim().toLowerCase();
  if (condition.isNotEmpty && summary == condition) return false;
  if (weather.alerts.isNotEmpty &&
      summary == weather.alerts.first.headline.trim().toLowerCase()) {
    return false;
  }
  return true;
}

class _WeatherInsightCard extends StatelessWidget {
  const _WeatherInsightCard({required this.weather});

  final DashboardWeather weather;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: 10,
      ),
      decoration: BoxDecoration(
        color: cs.primaryContainer.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: cs.primary.withValues(alpha: 0.18)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: cs.primary.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.auto_awesome_rounded, size: 17, color: cs.primary),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Weather insight',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: cs.primary,
                  ),
                ),
                Text(
                  weather.smartSummary,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
          if (weather.sunrise != null || weather.sunset != null)
            Text(
              weather.isDay
                  ? 'Sunset\n${weather.sunset ?? '—'}'
                  : 'Sunrise\n${weather.sunrise ?? '—'}',
              textAlign: TextAlign.end,
              style: TextStyle(
                fontSize: 10,
                height: 1.25,
                color: cs.onSurfaceVariant,
              ),
            ),
        ],
      ),
    );
  }
}

class _WeatherAlertCard extends StatelessWidget {
  const _WeatherAlertCard({required this.alert});

  final WeatherAlert alert;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: cs.errorContainer.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: cs.error.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.warning_amber_rounded, color: cs.error),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  alert.event ?? 'Weather alert',
                  style: TextStyle(
                    color: cs.error,
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  alert.headline,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ConditionsStrip extends StatelessWidget {
  const _ConditionsStrip({required this.weather});

  final DashboardWeather weather;

  @override
  Widget build(BuildContext context) {
    final textSecondary = AppThemeColors.textSecondaryColor(context);
    final items = <(IconData, String, String)>[
      if (weather.humidity != null)
        (Icons.water_drop_outlined, 'Humidity', '${weather.humidity}%'),
      if (weather.windSpeedKmh != null)
        (
          Icons.air_rounded,
          'Wind ${weather.windDirection ?? ''}'.trim(),
          '${weather.windSpeedKmh!.round()} km/h',
        ),
      if (weather.uvIndex != null)
        (Icons.wb_sunny_outlined, 'UV ${weather.uvLabel}', '${weather.uvIndex}'),
    ];

    if (items.isEmpty) return const SizedBox.shrink();

    return CRMCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.md,
      ),
      child: Row(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0)
              Container(
                width: 1,
                height: 36,
                color: Theme.of(context)
                    .colorScheme
                    .outlineVariant
                    .withValues(alpha: 0.5),
              ),
            Expanded(
              child: Column(
                children: [
                  Icon(items[i].$1, size: 18, color: textSecondary),
                  const SizedBox(height: 4),
                  Text(
                    items[i].$3,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                    ),
                  ),
                  Text(
                    items[i].$2,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: textSecondary),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _HourlyTile extends StatelessWidget {
  const _HourlyTile({required this.point});

  final WeatherHourlyPoint point;

  @override
  Widget build(BuildContext context) {
    final textSecondary = AppThemeColors.textSecondaryColor(context);
    final label = DateFormat.jm().format(point.time);

    return CRMCard(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      child: SizedBox(
        width: 68,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 10, color: textSecondary),
            ),
            const SizedBox(height: 4),
            WeatherMoodAnimation(
              kind: point.kind,
              size: 32,
              isDay: point.isDay,
            ),
            const SizedBox(height: 4),
            Text(
              '${point.temperatureC.round()}°',
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
            if (point.precipitationChance != null)
              Text(
                '${point.precipitationChance}%',
                style: TextStyle(fontSize: 9, color: textSecondary),
              ),
          ],
        ),
      ),
    );
  }
}

class _DailyRow extends StatelessWidget {
  const _DailyRow({required this.point});

  final WeatherDailyPoint point;

  String _dayLabel(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(date.year, date.month, date.day);
    if (day == today) return 'Today';
    if (day == today.add(const Duration(days: 1))) return 'Tomorrow';
    return DateFormat('EEE').format(date);
  }

  @override
  Widget build(BuildContext context) {
    final textSecondary = AppThemeColors.textSecondaryColor(context);

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      child: Row(
        children: [
          SizedBox(
            width: 64,
            child: Text(
              _dayLabel(point.date),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            ),
          ),
          WeatherMoodAnimation(
            kind: point.kind,
            size: 36,
            isDay: true,
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(
              point.conditionLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: textSecondary),
            ),
          ),
          if (point.precipitationChance != null)
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Text(
                '${point.precipitationChance}%',
                style: TextStyle(fontSize: 11, color: textSecondary),
              ),
            ),
          const SizedBox(width: 6),
          Text(
            '${point.lowC.round()}°',
            style: TextStyle(fontSize: 13, color: textSecondary),
          ),
          const SizedBox(width: 4),
          SizedBox(
            width: 26,
            child: Text(
              '${point.highC.round()}°',
              textAlign: TextAlign.end,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}
