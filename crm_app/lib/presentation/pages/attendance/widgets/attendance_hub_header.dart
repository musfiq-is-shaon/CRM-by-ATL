import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../data/models/shift_model.dart';
import '../../../providers/attendance_provider.dart';
import '../../../providers/shift_provider.dart';
import '../../../../core/theme/theme_extensions.dart';
import '../../../widgets/crm_card.dart';

/// Compact week strip at the top of the Attendance hub.
class AttendanceHubHeader extends ConsumerStatefulWidget {
  const AttendanceHubHeader({super.key});

  @override
  ConsumerState<AttendanceHubHeader> createState() =>
      _AttendanceHubHeaderState();
}

class _AttendanceHubHeaderState extends ConsumerState<AttendanceHubHeader> {
  Future<void> _refresh() async {
    ref.invalidate(attendanceWeekRollupProvider);
    ref.invalidate(userProfileShiftProvider);
    await ref.read(attendanceProvider.notifier).loadToday();
    await ref.read(shiftProvider.notifier).loadShifts();
    await ref.read(attendanceWeekRollupProvider.future);
  }

  @override
  Widget build(BuildContext context) {
    final dark = context.themeDark;
    final title = AttendanceCardTone.title(dark);
    final subtitle = AttendanceCardTone.subtitle(dark);
    final att = ref.watch(attendanceProvider);
    final today = att.todayAttendance;
    final noShift =
        today?.hasShiftAssigned == false || today?.safeStatus == 'no_shift';
    final weekAsync = ref.watch(attendanceWeekRollupProvider);
    final profileShiftAsync = ref.watch(userProfileShiftProvider);
    final todaySnap = WorkShift.fromAttendanceDaySnapshot(today);
    final snapHasTimes =
        todaySnap != null &&
        todaySnap.startTime.trim().isNotEmpty &&
        todaySnap.endTime.trim().isNotEmpty;
    final profileW = profileShiftAsync.valueOrNull;
    final profileHasTimes =
        profileW != null &&
        profileW.startTime.trim().isNotEmpty &&
        profileW.endTime.trim().isNotEmpty;
    final String shiftLine = snapHasTimes
        ? todaySnap.timingDisplayLine
        : profileHasTimes
        ? profileW.timingDisplayLine
        : profileShiftAsync.when(
            skipLoadingOnReload: true,
            data: (w) => w?.timingDisplayLine ?? 'No shift assigned',
            loading: () => 'Loading shift…',
            error: (_, _) => 'Could not load shift',
          );

    return Padding(
      padding: AppThemeColors.pagePaddingHorizontal.copyWith(
        top: AppThemeColors.pagePaddingAll.top,
        bottom: 8,
      ),
      child: CRMCard(
        padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text(
                  'This week',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: title,
                  ),
                ),
                const SizedBox(width: 8),
                Icon(Icons.schedule_rounded, size: 14, color: subtitle),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    shiftLine,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: subtitle,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Refresh',
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints.tightFor(
                    width: 28,
                    height: 28,
                  ),
                  onPressed: att.isLoading ? null : _refresh,
                  icon: Icon(Icons.refresh_rounded, size: 16, color: subtitle),
                ),
              ],
            ),
            const SizedBox(height: 8),
            weekAsync.when(
              data: (r) => _WeekMetrics(rollup: r),
              loading: () => ClipRRect(
                borderRadius: BorderRadius.circular(2),
                child: LinearProgressIndicator(
                  minHeight: 2,
                  color: AttendanceCardTone.present(dark),
                  backgroundColor: AttendanceCardTone.well(dark),
                ),
              ),
              error: (e, _) => Text(
                'Week summary unavailable',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: subtitle),
              ),
            ),
            if (noShift) ...[
              const SizedBox(height: 6),
              Text(
                'Check-in is off for this account. Contact HR.',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  color: AttendanceCardTone.lateTone(dark),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _WeekMetrics extends StatelessWidget {
  const _WeekMetrics({required this.rollup});

  final AttendanceWeekRollup rollup;

  @override
  Widget build(BuildContext context) {
    final dark = context.themeDark;
    final metrics = <_Metric>[
      _Metric('Present', rollup.present, AttendanceCardTone.present(dark)),
      _Metric('Late', rollup.late, AttendanceCardTone.lateTone(dark)),
      _Metric('Absent', rollup.absent, AttendanceCardTone.absent(dark)),
    ];

    return Row(
      children: [
        for (var i = 0; i < metrics.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(child: _MetricCell(metric: metrics[i])),
        ],
      ],
    );
  }
}

class _Metric {
  const _Metric(this.label, this.count, this.color);

  final String label;
  final int count;
  final Color color;
}

class _MetricCell extends StatelessWidget {
  const _MetricCell({required this.metric});

  final _Metric metric;

  @override
  Widget build(BuildContext context) {
    final dark = context.themeDark;
    final quiet = AttendanceCardTone.subtitle(dark);
    final countColor = metric.count == 0 ? quiet : metric.color;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          '${metric.count}',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            height: 1,
            color: countColor,
          ),
        ),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            metric.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: quiet,
            ),
          ),
        ),
      ],
    );
  }
}
