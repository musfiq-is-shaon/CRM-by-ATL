import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../widgets/error_widget.dart' as app_widgets;
import '../../widgets/loading_widget.dart';
import '../../widgets/app_semantic_pill.dart';
import '../../widgets/crm_card.dart';
import '../../widgets/ops/ops.dart';
import '../../providers/attendance_provider.dart';
import '../../providers/attendance_reconciliation_provider.dart';
import '../../providers/shift_provider.dart';
import 'attendance_admin_access.dart';
import 'reconciliation_team_page.dart';
import 'team_attendance_tab.dart';
import 'widgets/attendance_hub_header.dart';
import 'widgets/records_list.dart';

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
      Theme.of(context).brightness,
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
    await ref.read(attendanceReconciliationProvider.notifier).loadMine();
    await ref.read(shiftProvider.notifier).loadShifts();
    await ref.read(attendanceWeekRollupProvider.future);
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
                    final dark =
                        Theme.of(context).brightness == Brightness.dark;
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
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(attendanceProvider.notifier).loadRecords(period: 'month');
    });
  }

  Future<void> _refresh() async {
    ref.invalidate(attendanceWeekRollupProvider);
    ref.invalidate(userProfileShiftProvider);
    final n = ref.read(attendanceProvider.notifier);
    await n.loadRecords(period: ref.read(attendanceProvider).period);
    await ref.read(attendanceProvider.notifier).loadToday();
    await ref.read(shiftProvider.notifier).loadShifts();
    await ref.read(attendanceWeekRollupProvider.future);
  }

  @override
  Widget build(BuildContext context) {
    final att = ref.watch(attendanceProvider);
    return RefreshIndicator(
      onRefresh: _refresh,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: AppThemeColors.listPagePadding,
        child: RecordsList(state: att, showHeading: false),
      ),
    );
  }
}
