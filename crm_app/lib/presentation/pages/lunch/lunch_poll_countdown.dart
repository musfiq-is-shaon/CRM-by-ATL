import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../../core/utils/lunch_poll_schedule.dart';
import '../../../data/models/lunch_model.dart';

/// Rebuilds [builder] about once a second so poll UI can show remaining time
/// and lock voting when the deadline passes — no pull-to-refresh.
class LunchPollNowBuilder extends StatefulWidget {
  const LunchPollNowBuilder({
    super.key,
    required this.builder,
    this.deadline,
  });

  final DateTime? deadline;
  final Widget Function(BuildContext context, DateTime now) builder;

  @override
  State<LunchPollNowBuilder> createState() => _LunchPollNowBuilderState();
}

class _LunchPollNowBuilderState extends State<LunchPollNowBuilder>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick)..start();
  }

  @override
  void didUpdateWidget(LunchPollNowBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.deadline != widget.deadline) {
      _now = DateTime.now();
      if (!_ticker.isActive) _ticker.start();
    }
  }

  void _onTick(Duration _) {
    final now = DateTime.now();
    if (now.year == _now.year &&
        now.month == _now.month &&
        now.day == _now.day &&
        now.hour == _now.hour &&
        now.minute == _now.minute &&
        now.second == _now.second) {
      return;
    }
    setState(() => _now = now);
    final deadline = widget.deadline;
    if (deadline != null && now.isAfter(deadline) && _ticker.isActive) {
      _ticker.stop();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _now);
}

DateTime? lunchPollCountdownDeadline(LunchPoll poll) {
  return lunchPollDeadline(
    endTime: poll.endTime,
    pollDate: poll.date,
    status: poll.status,
  );
}

/// Remaining time until [deadline], e.g. `2h 04m 12s left`.
String formatLunchPollRemaining(Duration remaining) {
  if (remaining.isNegative || remaining.inSeconds <= 0) return 'Ended';
  final total = remaining.inSeconds;
  final h = total ~/ 3600;
  final m = (total % 3600) ~/ 60;
  final s = total % 60;
  final ss = s.toString().padLeft(2, '0');
  if (h > 0) {
    return '${h}h ${m.toString().padLeft(2, '0')}m ${ss}s left';
  }
  if (m > 0) {
    return '${m}m ${ss}s left';
  }
  return '${s}s left';
}
