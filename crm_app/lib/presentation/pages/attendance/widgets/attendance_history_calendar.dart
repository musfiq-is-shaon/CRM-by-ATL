import 'package:flutter/material.dart';

import '../../../../core/theme/theme_extensions.dart';
import '../../../../data/models/attendance_model.dart';
import '../../../widgets/crm_card.dart';
import '../../../widgets/status_badge.dart';
import 'attendance_location_row.dart';

/// Month calendar for the Attendance history tab.
class AttendanceHistoryCalendar extends StatelessWidget {
  const AttendanceHistoryCalendar({
    super.key,
    required this.month,
    required this.selected,
    required this.records,
    required this.loading,
    this.error,
    required this.canGoForward,
    required this.onPrevious,
    required this.onNext,
    required this.onSelect,
  });

  final DateTime month;
  final DateTime? selected;
  final List<AttendanceRecord> records;
  final bool loading;
  final String? error;
  final bool canGoForward;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) {
    final dark = context.themeDark;
    final title = AttendanceCardTone.title(dark);
    final subtitle = AttendanceCardTone.subtitle(dark);
    final byDay = _recordsByDay(records);
    final counts = _monthCounts(byDay, month);
    final selectedRecord = selected == null
        ? null
        : byDay[_dayKey(selected!)];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            _MonthButton(
              icon: Icons.chevron_left_rounded,
              tooltip: 'Previous month',
              onPressed: onPrevious,
              color: title,
            ),
            Expanded(
              child: Text(
                '${_months[month.month - 1]} ${month.year}',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.3,
                  color: title,
                ),
              ),
            ),
            _MonthButton(
              icon: Icons.chevron_right_rounded,
              tooltip: 'Next month',
              onPressed: canGoForward ? onNext : null,
              color: title,
            ),
          ],
        ),
        if (loading)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: LinearProgressIndicator(
                minHeight: 2,
                color: AttendanceCardTone.present(dark),
                backgroundColor: AttendanceCardTone.well(dark),
              ),
            ),
          ),
        const SizedBox(height: 10),
        Row(
          children: [
            for (final label in _weekdays)
              Expanded(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: subtitle,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        for (final week in _weeks(month)) ...[
          const SizedBox(height: 4),
          Row(
            children: [
              for (final day in week)
                Expanded(
                  child: _DayCell(
                    day: day,
                    month: month,
                    record: byDay[_dayKey(day)],
                    selected: selected != null && _sameDay(selected!, day),
                    onSelect: onSelect,
                  ),
                ),
            ],
          ),
        ],
        if ((error ?? '').trim().isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            'Could not load this month',
            style: TextStyle(fontSize: 12, color: subtitle),
          ),
        ],
        const SizedBox(height: 12),
        _CountLine(counts: counts),
        const SizedBox(height: 12),
        _SelectedDay(
          day: selected,
          record: selectedRecord,
        ),
      ],
    );
  }
}

class _MonthButton extends StatelessWidget {
  const _MonthButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    required this.color,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints.tightFor(width: 32, height: 32),
      icon: Icon(
        icon,
        size: 22,
        color: onPressed == null ? color.withValues(alpha: 0.28) : color,
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.month,
    required this.record,
    required this.selected,
    required this.onSelect,
  });

  final DateTime day;
  final DateTime month;
  final AttendanceRecord? record;
  final bool selected;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) {
    final dark = context.themeDark;
    final inMonth = day.month == month.month && day.year == month.year;
    final today = _sameDay(day, DateTime.now());
    final tone = record == null ? null : _markColor(context, record!);
    final ink = selected
        ? (tone == null
            ? AttendanceCardTone.title(dark)
            : (dark ? const Color(0xFF141218) : Colors.white))
        : inMonth
            ? AttendanceCardTone.title(dark)
            : AttendanceCardTone.subtitle(dark).withValues(alpha: 0.45);
    final fill = !inMonth
        ? Colors.transparent
        : selected
            ? (tone ?? AttendanceCardTone.well(dark))
            : tone == null
                ? Colors.transparent
                : tone.withValues(alpha: dark ? 0.22 : 0.16);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: inMonth ? () => onSelect(day) : null,
      child: SizedBox(
        height: 46,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 30,
              height: 30,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: fill,
                shape: BoxShape.circle,
                border: today && !selected
                    ? Border.all(
                        color: AttendanceCardTone.title(dark),
                        width: 1.4,
                      )
                    : null,
              ),
              child: Text(
                '${day.day}',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight:
                      today || selected ? FontWeight.w700 : FontWeight.w500,
                  color: ink,
                  height: 1,
                ),
              ),
            ),
            const SizedBox(height: 3),
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: inMonth && tone != null ? tone : Colors.transparent,
                shape: BoxShape.circle,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CountLine extends StatelessWidget {
  const _CountLine({required this.counts});

  final _MonthCounts counts;

  @override
  Widget build(BuildContext context) {
    final dark = context.themeDark;
    final quiet = AttendanceCardTone.subtitle(dark);
    final items = <(String, int, Color)>[
      ('Present', counts.present, AttendanceCardTone.present(dark)),
      ('Late', counts.late, AttendanceCardTone.lateTone(dark)),
      ('Absent', counts.absent, AttendanceCardTone.absent(dark)),
      if (counts.half > 0)
        ('Half day', counts.half, StatusInk.foreground(dark, StatusTone.active)),
      if (counts.early > 0)
        (
          'Early',
          counts.early,
          StatusInk.foreground(dark, StatusTone.warn),
        ),
    ];
    return Wrap(
      spacing: 12,
      runSpacing: 6,
      children: [
        for (final item in items)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: item.$3,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 5),
              Text(
                '${item.$2}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: item.$2 == 0 ? quiet : item.$3,
                ),
              ),
              const SizedBox(width: 3),
              Text(
                item.$1,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: quiet,
                ),
              ),
            ],
          ),
      ],
    );
  }
}

class _SelectedDay extends StatelessWidget {
  const _SelectedDay({required this.day, required this.record});

  final DateTime? day;
  final AttendanceRecord? record;

  @override
  Widget build(BuildContext context) {
    final dark = context.themeDark;
    final title = AttendanceCardTone.title(dark);
    final subtitle = AttendanceCardTone.subtitle(dark);
    if (day == null) {
      return Text(
        'Tap a day',
        style: TextStyle(fontSize: 13, color: subtitle),
      );
    }
    final heading =
        '${_weekdaysFull[day!.weekday - 1]}, ${day!.day} ${_months[day!.month - 1]}';
    if (record == null) {
      return _DetailCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              heading,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: title,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _sameDay(day!, DateTime.now())
                  ? 'No check-in yet'
                  : 'No attendance',
              style: TextStyle(fontSize: 13, color: subtitle),
            ),
          ],
        ),
      );
    }

    final tone = _statusColor(context, record!.status);
    final hours = record!.workingHoursDisplayLabel;
    final times = [
      'In ${record!.checkInTime != null ? _formatTime(record!.checkInTime!) : '--'}',
      'Out ${record!.checkOutTime != null ? _formatTime(record!.checkOutTime!) : '--'}',
      if (hours != null && hours.isNotEmpty) hours,
    ].join(' · ');
    final locIn = record!.locationIn?.trim() ?? '';
    final locOut = record!.locationOut?.trim() ?? '';

    return _DetailCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  heading,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: title,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: tone.withValues(alpha: dark ? 0.20 : 0.14),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  _statusLabel(record!.status),
                  style: TextStyle(
                    color: tone,
                    fontWeight: FontWeight.w600,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            times,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 13, color: subtitle),
          ),
          if (locIn.isNotEmpty && record!.checkInTime != null) ...[
            const SizedBox(height: 6),
            AttendanceLocationRow(
              icon: Icons.login_rounded,
              caption: 'In',
              value: locIn,
              textPrimary: title,
              textSecondary: subtitle,
              valueFontSize: 12,
            ),
          ],
          if (locOut.isNotEmpty && record!.checkOutTime != null) ...[
            const SizedBox(height: 4),
            AttendanceLocationRow(
              icon: Icons.logout_rounded,
              caption: 'Out',
              value: locOut,
              textPrimary: title,
              textSecondary: subtitle,
              valueFontSize: 12,
            ),
          ],
        ],
      ),
    );
  }
}

class _DetailCard extends StatelessWidget {
  const _DetailCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final dark = context.themeDark;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AttendanceCardTone.face(dark),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AttendanceCardTone.edge(dark)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: child,
      ),
    );
  }
}

class _MonthCounts {
  const _MonthCounts({
    required this.present,
    required this.late,
    required this.absent,
    required this.half,
    required this.early,
  });

  final int present;
  final int late;
  final int absent;
  final int half;
  final int early;
}

_MonthCounts _monthCounts(Map<String, AttendanceRecord> byDay, DateTime month) {
  var present = 0;
  var late = 0;
  var absent = 0;
  var half = 0;
  var early = 0;
  final prefix =
      '${month.year}-${month.month.toString().padLeft(2, '0')}';
  for (final record in byDay.values) {
    final key = _recordDayKey(record);
    if (key == null || !key.startsWith(prefix)) continue;
    if (record.isLate == true || record.status == 'late') {
      present++;
      late++;
      continue;
    }
    switch (record.status) {
      case 'present':
        present++;
        break;
      case 'absent':
        absent++;
        break;
      case 'half_day':
        half++;
        break;
      case 'early_leave':
        early++;
        break;
    }
  }
  return _MonthCounts(
    present: present,
    late: late,
    absent: absent,
    half: half,
    early: early,
  );
}

Map<String, AttendanceRecord> _recordsByDay(List<AttendanceRecord> records) {
  final map = <String, AttendanceRecord>{};
  for (final record in records) {
    final key = _recordDayKey(record);
    if (key == null) continue;
    map.putIfAbsent(key, () => record);
  }
  return map;
}

String? _recordDayKey(AttendanceRecord record) {
  final raw = record.date.trim();
  final head = raw.split(RegExp(r'[T ]')).first;
  if (RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(head)) return head;
  final parsed = _parseDay(raw);
  if (parsed != null) return _dayKey(parsed);
  final checkIn = record.checkInTime?.toLocal();
  if (checkIn == null) return null;
  return _dayKey(DateTime(checkIn.year, checkIn.month, checkIn.day));
}

Color _markColor(BuildContext context, AttendanceRecord record) {
  if (record.isLate == true) {
    return AttendanceCardTone.lateTone(context.themeDark);
  }
  return _statusColor(context, record.status);
}

List<List<DateTime>> _weeks(DateTime month) {
  final first = DateTime(month.year, month.month, 1);
  final start = first.subtract(Duration(days: first.weekday - 1));
  final last = DateTime(month.year, month.month + 1, 0);
  final weeks = <List<DateTime>>[];
  var cursor = start;
  while (!cursor.isAfter(last) || cursor.weekday != DateTime.monday) {
    weeks.add([
      for (var i = 0; i < 7; i++) cursor.add(Duration(days: i)),
    ]);
    cursor = cursor.add(const Duration(days: 7));
    if (weeks.length > 6) break;
  }
  return weeks;
}

Color _statusColor(BuildContext context, String status) {
  final dark = context.themeDark;
  return switch (status) {
    'present' => AttendanceCardTone.present(dark),
    'late' => AttendanceCardTone.lateTone(dark),
    'early_leave' => StatusInk.foreground(dark, StatusTone.warn),
    'half_day' => StatusInk.foreground(dark, StatusTone.active),
    'absent' => AttendanceCardTone.absent(dark),
    _ => StatusInk.foreground(dark, StatusTone.muted),
  };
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

String _dayKey(DateTime day) {
  final month = day.month.toString().padLeft(2, '0');
  final date = day.day.toString().padLeft(2, '0');
  return '${day.year}-$month-$date';
}

DateTime? _parseDay(String raw) {
  final text = raw.trim();
  if (text.isEmpty) return null;
  final head = text.split(RegExp(r'[T ]')).first;
  final iso = DateTime.tryParse(head);
  if (iso != null) return DateTime(iso.year, iso.month, iso.day);
  final parts = head.split(RegExp(r'[/-]'));
  if (parts.length < 3) return null;
  final a = int.tryParse(parts[0]);
  final b = int.tryParse(parts[1]);
  final c = int.tryParse(parts[2]);
  if (a == null || b == null || c == null) return null;
  if (a > 31) return DateTime(a, b, c);
  if (c > 31) return DateTime(c, b, a);
  return null;
}

bool _sameDay(DateTime a, DateTime b) {
  return a.year == b.year && a.month == b.month && a.day == b.day;
}

const _weekdays = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
const _weekdaysFull = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];
const _months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];
