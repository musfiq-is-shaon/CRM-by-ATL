import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../../core/theme/theme_extensions.dart';
import '../../widgets/error_widget.dart' as app_widgets;
import '../../widgets/loading_widget.dart';
import '../../widgets/app_semantic_pill.dart';
import '../../widgets/crm_card.dart';
import '../../widgets/ops/ops.dart';
import '../../../data/models/attendance_model.dart';
import '../../../data/repositories/attendance_repository.dart';
import '../../providers/attendance_provider.dart';
import '../../providers/attendance_reconciliation_provider.dart';
import '../../providers/shift_provider.dart';
import 'attendance_admin_access.dart';
import 'reconciliation_team_page.dart';
import 'team_attendance_tab.dart';
import 'widgets/attendance_history_calendar.dart';
import 'widgets/attendance_hub_header.dart';

/// Attendance hub (bottom nav or deep link): reconciliation request history, attendance records,
/// (JWT admin or Attendance RBAC admin) **team attendance** (all users),
/// and team reconciliation queue. Late reasons are submitted from the dashboard
/// after a late check-in.
class AttendanceHubPage extends ConsumerStatefulWidget {
  const AttendanceHubPage({super.key, this.initialTabIndex = 0});

  final int initialTabIndex;

  @override
  ConsumerState<AttendanceHubPage> createState() => _AttendanceHubPageState();
}

class _AttendanceHubPageState extends ConsumerState<AttendanceHubPage>
    with TickerProviderStateMixin {
  TabController? _tabs;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(attendanceProvider.notifier).loadToday();
      ref.read(shiftProvider.notifier).loadShifts();
    });
  }

  @override
  void dispose() {
    _tabs?.dispose();
    super.dispose();
  }

  void _syncTabController(int length) {
    if (_tabs != null && _tabs!.length == length) return;
    final previousIndex = _tabs?.index;
    _tabs?.dispose();
    var initial = widget.initialTabIndex.clamp(0, length - 1);
    if (previousIndex != null && previousIndex < length) {
      initial = previousIndex;
    }
    _tabs = TabController(
      length: length,
      vsync: this,
      initialIndex: initial,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isReviewer = canManageAttendanceReconciliations(ref);
    final tabCount = isReviewer ? 4 : 2;
    _syncTabController(tabCount);

    final tabs = <Widget>[
      const Tab(text: 'My requests'),
      const Tab(text: 'History'),
    ];
    if (isReviewer) {
      tabs.addAll(const [
        Tab(text: 'Team attendance'),
        Tab(text: 'Reconciliation'),
      ]);
    }

    final tabInk = ModuleAtmosphere.pageInk(
      ModuleKind.attendance,
      context.themeDark ? Brightness.dark : Brightness.light,
    );
    final views = <Widget>[
      const _ReconciliationRequestsTab(),
      const _AttendanceHistoryTab(),
    ];
    if (isReviewer) {
      views.addAll(const [
        TeamAttendanceTab(),
        AttendanceTeamReconciliationTab(),
      ]);
    }

    return OpsModuleScaffold(
      atmosphere: ModuleKind.attendance,
      title: 'Attendance',
      subtitle: 'Requests, history & team',
      body: Column(
        children: [
          const AttendanceHubHeader(),
          TabBar(
            controller: _tabs!,
            isScrollable: tabCount > 2,
            tabAlignment: tabCount > 2 ? TabAlignment.start : TabAlignment.fill,
            labelColor: tabInk,
            unselectedLabelColor: tabInk.withValues(alpha: 0.58),
            indicatorColor: tabInk,
            dividerColor: Colors.transparent,
            tabs: tabs,
          ),
          Expanded(
            child: TabBarView(
              controller: _tabs!,
              children: views,
            ),
          ),
        ],
      ),
    );
  }
}

class _ReconciliationRequestsTab extends ConsumerStatefulWidget {
  const _ReconciliationRequestsTab();

  @override
  ConsumerState<_ReconciliationRequestsTab> createState() =>
      _ReconciliationRequestsTabState();
}

class _ReconciliationRequestsTabState
    extends ConsumerState<_ReconciliationRequestsTab> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(attendanceReconciliationProvider.notifier).loadMine();
    });
  }

  Future<void> _refresh() async {
    ref.invalidate(attendanceWeekRollupProvider);
    ref.invalidate(userProfileShiftProvider);
    await Future.wait([
      ref.read(attendanceReconciliationProvider.notifier).loadMine(),
      ref.read(shiftProvider.notifier).loadShifts(),
      ref.read(attendanceWeekRollupProvider.future),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final rec = ref.watch(attendanceReconciliationProvider);

    return RefreshIndicator(
      onRefresh: _refresh,
      child: rec.isLoading && rec.items.isEmpty
          ? const ListSkeletonLoader(
              itemCount: 4,
              padding: AppThemeColors.listPagePadding,
            )
          : rec.items.isEmpty
              ? ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: AppThemeColors.listPagePadding,
                  children: const [
                    app_widgets.EmptyStateWidget(
                      title: 'No reconciliation requests yet',
                      subtitle:
                          'Late check-in reasons you submit will appear here',
                      icon: Icons.history_edu_outlined,
                    ),
                  ],
                )
              : ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: AppThemeColors.listPagePadding,
                  itemCount: rec.items.length,
                  itemBuilder: (context, i) {
                    final row = rec.items[i];
                    final dark = context.themeDark;
                    final AppSemanticTone tone;
                    final String label;
                    switch (row.status) {
                      case 'approved':
                        tone = AppSemanticTone.success;
                        label = 'Approved';
                        break;
                      case 'rejected':
                        tone = AppSemanticTone.danger;
                        label = 'Rejected';
                        break;
                      default:
                        tone = AppSemanticTone.warning;
                        label = 'Pending';
                    }
                    final title = AttendanceCardTone.title(dark);
                    final subtitleInk = AttendanceCardTone.subtitle(dark);
                    final note = row.reviewNote?.trim() ?? '';
                    final when = row.createdAt == null
                        ? ''
                        : _shortDate(row.createdAt!);
                    final meta = [
                      if (when.isNotEmpty) when,
                      if (note.isNotEmpty) note,
                    ].join(' · ');
                    return CRMCard(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  row.reason,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: title,
                                    height: 1.25,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              AppSemanticPill(label: label, tone: tone),
                            ],
                          ),
                          if (meta.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              meta,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                color: subtitleInk,
                              ),
                            ),
                          ],
                        ],
                      ),
                    );
                  },
                ),
    );
  }
}

class _YearSpan {
  const _YearSpan({required this.id, required this.year, this.period});

  final String id;
  final int year;
  final String? period;
}

String _shortDate(DateTime d) {
  final l = d.toLocal();
  return '${l.year}-${l.month.toString().padLeft(2, '0')}-${l.day.toString().padLeft(2, '0')}';
}

class _AttendanceHistoryTab extends ConsumerStatefulWidget {
  const _AttendanceHistoryTab();

  @override
  ConsumerState<_AttendanceHistoryTab> createState() =>
      _AttendanceHistoryTabState();
}

class _AttendanceHistoryTabState extends ConsumerState<_AttendanceHistoryTab> {
  late DateTime _month;
  DateTime? _selected;
  final Map<String, List<AttendanceRecord>> _cache = {};
  final Set<String> _inflight = {};
  final Map<String, int> _spanRequest = {};
  String? _loadingKey;
  String? _error;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _month = DateTime(now.year, now.month);
    _selected = DateTime(now.year, now.month, now.day);
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadMonth());
  }

  String get _monthKey => '${_month.year}-${_month.month}';

  String _ymd(DateTime day) {
    final month = day.month.toString().padLeft(2, '0');
    final date = day.day.toString().padLeft(2, '0');
    return '${day.year}-$month-$date';
  }

  Future<void> _loadMonth({bool force = false}) async {
    final month = _month;
    final now = DateTime.now();
    final key = '${month.year}-${month.month}';
    final span = _yearSpan(month, now);
    if (!force && _cache.containsKey(key)) return;
    if (!force && _inflight.contains(span.id)) {
      setState(() {
        _loadingKey = key;
        _error = null;
      });
      return;
    }
    final request = ++_request;
    _spanRequest[span.id] = request;
    _inflight.add(span.id);
    setState(() {
      _loadingKey = key;
      _error = null;
    });
    try {
      final repo = ref.read(attendanceRepositoryProvider);
      final result = await _fetchSpan(repo, span);
      if (!mounted || _spanRequest[span.id] != request) return;
      final grouped = _groupByMonth(result.records);
      if (span.id == 'year') {
        final monthRows = await repo.getRecords(period: 'month');
        if (!mounted || _spanRequest[span.id] != request) return;
        final currentKey = '${now.year}-${now.month}';
        grouped[currentKey] = [
          ...grouped[currentKey] ?? const [],
          ..._groupByMonth(monthRows.records)[currentKey] ?? const [],
        ];
      }
      setState(() {
        if (force) {
          _cache.removeWhere((entry, _) => _inSpan(entry, span));
        }
        for (final entry in grouped.entries) {
          if (!_inSpan(entry.key, span)) continue;
          _cache[entry.key] = _preferDays(entry.value);
        }
        _fillSpan(span, now);
        if (_yearSpan(_month, DateTime.now()).id == span.id) {
          _loadingKey = null;
        }
      });
    } catch (_) {
      if (!mounted || _spanRequest[span.id] != request) return;
      setState(() {
        if (_yearSpan(_month, DateTime.now()).id == span.id) {
          _loadingKey = null;
          _error = 'Could not load this month';
        }
      });
    } finally {
      if (_spanRequest[span.id] == request) _inflight.remove(span.id);
    }
  }

  Future<AttendanceRecordsResult> _fetchSpan(
    AttendanceRepository repo,
    _YearSpan span,
  ) {
    if (span.period != null) return repo.getRecords(period: span.period!);
    return repo.getRecords(
      period: '',
      dateFrom: _ymd(DateTime(span.year, 1, 1)),
      dateTo: _ymd(DateTime(span.year, 12, 31)),
    );
  }

  _YearSpan _yearSpan(DateTime month, DateTime now) {
    if (month.year == now.year) {
      return _YearSpan(id: 'year', year: now.year, period: 'year');
    }
    if (month.year == now.year - 1) {
      return _YearSpan(id: 'last_year', year: month.year, period: 'last_year');
    }
    return _YearSpan(id: 'y${month.year}', year: month.year);
  }

  bool _inSpan(String key, _YearSpan span) {
    final parts = key.split('-');
    if (parts.length != 2) return false;
    return int.tryParse(parts[0]) == span.year;
  }

  void _fillSpan(_YearSpan span, DateTime now) {
    final lastMonth = span.year == now.year ? now.month : 12;
    for (var month = 1; month <= lastMonth; month++) {
      _cache.putIfAbsent('${span.year}-$month', () => const []);
    }
  }

  List<AttendanceRecord> _preferDays(List<AttendanceRecord> rows) {
    final byDay = <String, AttendanceRecord>{};
    for (final record in rows) {
      final day = _dayKeyOf(record);
      if (day == null) continue;
      final current = byDay[day];
      if (current == null || _dayRank(record) >= _dayRank(current)) {
        byDay[day] = record;
      }
    }
    return byDay.values.toList();
  }

  int _dayRank(AttendanceRecord record) {
    if (record.checkInTime != null || record.checkOutTime != null) return 3;
    switch (record.status) {
      case 'present':
      case 'late':
      case 'half_day':
      case 'early_leave':
        return 2;
      case 'absent':
        return 1;
      default:
        return 0;
    }
  }

  Map<String, List<AttendanceRecord>> _groupByMonth(
    List<AttendanceRecord> records,
  ) {
    final grouped = <String, List<AttendanceRecord>>{};
    for (final record in records) {
      final day = _monthOf(record);
      if (day == null) continue;
      final key = '${day.year}-${day.month}';
      grouped.putIfAbsent(key, () => []).add(record);
    }
    return grouped;
  }

  DateTime? _monthOf(AttendanceRecord record) {
    final day = _dayKeyOf(record);
    if (day == null) return null;
    return DateTime(
      int.parse(day.substring(0, 4)),
      int.parse(day.substring(5, 7)),
    );
  }

  List<AttendanceRecord> _throughToday(List<AttendanceRecord> rows) {
    final today = _ymd(DateTime.now());
    return [
      for (final record in rows)
        if (_dayKeyOf(record) case final day? when day.compareTo(today) <= 0)
          record,
    ];
  }

  String? _dayKeyOf(AttendanceRecord record) {
    final raw = record.date.trim();
    final head = raw.split(RegExp(r'[T ]')).first;
    if (RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(head)) return head;
    final checkIn = record.checkInTime?.toLocal();
    if (checkIn == null) return null;
    final month = checkIn.month.toString().padLeft(2, '0');
    final date = checkIn.day.toString().padLeft(2, '0');
    return '${checkIn.year}-$month-$date';
  }

  void _shiftMonth(int delta) {
    final next = DateTime(_month.year, _month.month + delta);
    final now = DateTime.now();
    if (next.year > now.year ||
        (next.year == now.year && next.month > now.month)) {
      return;
    }
    setState(() {
      _month = next;
      final selected = _selected;
      if (selected == null ||
          selected.year != next.year ||
          selected.month != next.month) {
        _selected = next.year == now.year && next.month == now.month
            ? DateTime(now.year, now.month, now.day)
            : DateTime(next.year, next.month, 1);
      }
    });
    _loadMonth();
  }

  Future<void> _refresh() async {
    ref.invalidate(attendanceWeekRollupProvider);
    ref.invalidate(userProfileShiftProvider);
    await Future.wait([
      _loadMonth(force: true),
      ref.read(attendanceProvider.notifier).loadToday(),
      ref.read(shiftProvider.notifier).loadShifts(),
      ref.read(attendanceWeekRollupProvider.future),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final canGoForward = _month.year < now.year ||
        (_month.year == now.year && _month.month < now.month);
    return RefreshIndicator(
      onRefresh: _refresh,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: AppThemeColors.listPagePadding,
        child: AttendanceHistoryCalendar(
          month: _month,
          selected: _selected,
          records: _throughToday(_cache[_monthKey] ?? const []),
          loading: _loadingKey == _monthKey,
          error: _error,
          canGoForward: canGoForward,
          onPrevious: () => _shiftMonth(-1),
          onNext: () => _shiftMonth(1),
          onSelect: (day) => setState(() => _selected = day),
        ),
      ),
    );
  }
}
