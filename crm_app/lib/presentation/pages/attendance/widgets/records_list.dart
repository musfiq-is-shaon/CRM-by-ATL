import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../providers/attendance_provider.dart';
import '../../../../data/models/attendance_model.dart';
import '../../../widgets/app_motion.dart';
import '../../../widgets/crm_card.dart';
import '../../../widgets/ops/ops.dart';
import '../../../widgets/status_badge.dart';
import 'attendance_location_row.dart';

class RecordsList extends ConsumerStatefulWidget {
  final AttendanceState state;

  /// When embedded in [AttendanceHubPage], hide the duplicate page title.
  final bool showHeading;

  const RecordsList({super.key, required this.state, this.showHeading = true});

  @override
  ConsumerState<RecordsList> createState() => _RecordsListState();
}

class _RecordsListState extends ConsumerState<RecordsList> {
  DateTime? _focusDay;

  List<AttendanceRecord> get _visibleRecords {
    final all = widget.state.records;
    final day = _focusDay;
    if (day == null) return all;
    final key =
        '${day.year.toString().padLeft(4, '0')}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';
    return all.where((r) => r.date.startsWith(key)).toList();
  }

  @override
  Widget build(BuildContext context) {
    final textPrimary = AppThemeColors.textPrimaryColor(context);

    final periods = ['today', 'week', 'month', 'last_month', 'year'];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            if (widget.showHeading)
              Expanded(
                child: Text(
                  'Attendance Records',
                  style: AppTypography.sectionTitle(context)?.copyWith(
                        color: textPrimary,
                        fontWeight: FontWeight.bold,
                      ),
                ),
              )
            else
              const Spacer(),
            OpsMenuCapsule<String>(
              icon: Icons.date_range_rounded,
              label: 'Period',
              value: widget.state.period,
              onChanged: (value) {
                ref.read(attendanceProvider.notifier).loadRecords(period: value);
              },
              options: periods
                  .map(
                    (p) => OpsMenuOption(value: p, label: _formatPeriod(p)),
                  )
                  .toList(),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        _AttendanceWeekStrip(
          selected: _focusDay,
          onSelect: (day) => setState(() {
            _focusDay = _focusDay != null &&
                    _focusDay!.year == day.year &&
                    _focusDay!.month == day.month &&
                    _focusDay!.day == day.day
                ? null
                : day;
          }),
        ),
        const SizedBox(height: AppSpacing.md),
        if (widget.state.records.isEmpty)
          Center(
            child: Column(
              children: [
                Icon(
                  Icons.history,
                  size: 64,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'No records found',
                  style: TextStyle(
                    fontSize: 16,
                    color: AppThemeColors.textSecondaryColor(context),
                  ),
                ),
                Text(
                  'for ${widget.state.period}',
                  style: TextStyle(
                    fontSize: 14,
                    color: AppThemeColors.textSecondaryColor(context),
                  ),
                ),
              ],
            ),
          )
        else
          ListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _visibleRecords.length,
            itemBuilder: (context, index) {
              final record = _visibleRecords[index];
              return RecordTile(record: record);
            },
          ),
      ],
    );
  }

  String _formatPeriod(String period) {
    return switch (period) {
      'today' => 'Today',
      'week' => 'This Week',
      'month' => 'This Month',
      'last_month' => 'Last Month',
      'year' => 'This Year',
      _ => period.replaceAll('_', ' ').toUpperCase(),
    };
  }
}

class RecordTile extends StatelessWidget {
  final AttendanceRecord record;

  /// When set (e.g. team attendance), shown above the date.
  final String? userHeader;

  const RecordTile({super.key, required this.record, this.userHeader});

  Color statusColor(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return switch (record.status) {
      'present' => AttendanceCardTone.present(dark),
      'late' => AttendanceCardTone.lateTone(dark),
      'early_leave' => StatusInk.foreground(dark, StatusTone.warn),
      'half_day' => StatusInk.foreground(dark, StatusTone.active),
      'absent' => AttendanceCardTone.absent(dark),
      'exempt' => StatusInk.foreground(dark, StatusTone.muted),
      _ => StatusInk.foreground(dark, StatusTone.muted),
    };
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final statusColor = this.statusColor(context);
    final textPrimary = AttendanceCardTone.title(dark);
    final textSecondary = AttendanceCardTone.subtitle(dark);
    final locIn = record.locationIn?.trim() ?? '';
    final locOut = record.locationOut?.trim() ?? '';
    final showLocIn = locIn.isNotEmpty && record.checkInTime != null;
    final showLocOut = locOut.isNotEmpty && record.checkOutTime != null;
    final statusLabel = _statusLabel(record.status);
    final chipBg = statusColor.withValues(alpha: dark ? 0.20 : 0.14);

    final hours = record.workingHoursDisplayLabel;
    final times = [
      'In ${record.checkInTime != null ? _formatTime(record.checkInTime!) : '--'}',
      'Out ${record.checkOutTime != null ? _formatTime(record.checkOutTime!) : '--'}',
      if (hours != null && hours.isNotEmpty) hours,
    ].join(' · ');

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: AttendanceCardTone.face(dark),
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AttendanceCardTone.edge(dark)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  userHeader != null && userHeader!.trim().isNotEmpty
                      ? userHeader!.trim()
                      : _friendlyDate(record.date),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: chipBg,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Text(
                  statusLabel,
                  style: TextStyle(
                    color: statusColor,
                    fontWeight: FontWeight.w600,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
          if (userHeader != null && userHeader!.trim().isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              record.date,
              style: TextStyle(fontSize: 12, color: textSecondary),
            ),
          ],
          const SizedBox(height: 2),
          Text(
            times,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12, color: textSecondary),
          ),
          if (showLocIn) ...[
            const SizedBox(height: 4),
            AttendanceLocationRow(
              icon: Icons.login_rounded,
              caption: 'In',
              value: locIn,
              textPrimary: textPrimary,
              textSecondary: textSecondary,
              valueFontSize: 12,
            ),
          ],
          if (showLocOut) ...[
            const SizedBox(height: 2),
            AttendanceLocationRow(
              icon: Icons.logout_rounded,
              caption: 'Out',
              value: locOut,
              textPrimary: textPrimary,
              textSecondary: textSecondary,
              valueFontSize: 12,
            ),
          ],
        ],
      ),
    );
  }
}

String _statusLabel(String status) {
  return switch (status) {
    'present' => 'Present',
    'late' => 'Late',
    'early_leave' => 'Early leave',
    'half_day' => 'Half day',
    'absent' => 'Absent',
    'exempt' => 'Exempt',
    'no_shift' => 'No shift',
    _ => status.replaceAll('_', ' '),
  };
}

String _formatTime(DateTime time) {
  final local = time.toLocal();
  final minute = local.minute.toString().padLeft(2, '0');
  final period = local.hour >= 12 ? 'PM' : 'AM';
  var hour12 = local.hour > 12 ? local.hour - 12 : local.hour;
  if (hour12 == 0) hour12 = 12;
  return '$hour12:$minute $period';
}

class _AttendanceWeekStrip extends StatelessWidget {
  const _AttendanceWeekStrip({
    required this.selected,
    required this.onSelect,
  });

  final DateTime? selected;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final start = now.subtract(Duration(days: now.weekday - 1));
    final cs = Theme.of(context).colorScheme;
    return SizedBox(
      height: 64,
      child: Row(
        children: [
          for (var i = 0; i < 7; i++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: _DayChip(
                  weekday: _weekdays[i],
                  day: start.add(Duration(days: i)),
                  month: _months[start.add(Duration(days: i)).month - 1],
                  isToday: _sameDay(start.add(Duration(days: i)), now),
                  selected: selected != null &&
                      _sameDay(selected!, start.add(Duration(days: i))),
                  accent: cs.secondary,
                  onTap: () => onSelect(start.add(Duration(days: i))),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

bool _sameDay(DateTime a, DateTime b) {
  return a.year == b.year && a.month == b.month && a.day == b.day;
}

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

String _friendlyDate(String raw) {
  final parts = raw.split('-');
  if (parts.length < 3) return raw;
  final year = int.tryParse(parts[0]);
  final month = int.tryParse(parts[1]);
  final day = int.tryParse(parts[2].split('T').first);
  if (year == null ||
      month == null ||
      day == null ||
      month < 1 ||
      month > 12) {
    return raw;
  }
  final date = DateTime(year, month, day);
  final now = DateTime.now();
  final weekday = _sameDay(date, now) ? 'Today' : _weekdays[date.weekday - 1];
  return '$weekday, $day ${_months[month - 1]}';
}

class _DayChip extends StatelessWidget {
  const _DayChip({
    required this.weekday,
    required this.day,
    required this.month,
    required this.isToday,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  final String weekday;
  final DateTime day;
  final String month;
  final bool isToday;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final ink = selected ? Colors.white : cs.onSurface;
    final muted = selected ? Colors.white : cs.onSurfaceVariant;
    return PressableScale(
      onTap: onTap,
      child: AnimatedContainer(
        duration: AppMotion.fast,
        curve: AppMotion.standard,
        decoration: BoxDecoration(
          color: selected ? accent : cs.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              isToday ? 'Today' : weekday,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                height: 1.1,
                color: muted,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '${day.day}',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                height: 1,
                color: ink,
              ),
            ),
            Text(
              month,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                height: 1.1,
                color: muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
