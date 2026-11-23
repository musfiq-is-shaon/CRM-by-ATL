import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../../core/theme/theme_extensions.dart';
import '../../../core/utils/async_load_helper.dart';
import '../../../data/models/attendance_model.dart';
import '../../../data/models/shift_model.dart';
import '../../providers/attendance_provider.dart';
import '../../providers/attendance_reconciliation_provider.dart';
import '../../providers/shift_provider.dart';
import '../../widgets/app_semantic_pill.dart';
import '../../widgets/crm_card.dart';
import '../../widgets/list_page_state.dart';
import '../../widgets/loading_widget.dart';
import '../../widgets/ops/ops.dart';

String _teamRowDisplayName(
  AttendanceReconciliation row,
  List<UserShiftTiming>? timings,
) {
  final d = row.displayUserName.trim();
  if (d.isNotEmpty && d != 'User') return d;
  if (timings == null) return d.isNotEmpty ? d : 'User';
  final uid = row.effectiveApplicantUserId;
  for (final t in timings) {
    if (attendanceUserIdsEqual(t.user.id, uid)) {
      final n = t.user.name.trim();
      if (n.isNotEmpty) return n;
      final e = t.user.email.trim();
      if (e.isNotEmpty) return e;
    }
  }
  final em = row.user?.email.trim();
  if (em != null && em.isNotEmpty) {
    for (final t in timings) {
      if (t.user.email.trim().toLowerCase() == em.toLowerCase()) {
        final n = t.user.name.trim();
        if (n.isNotEmpty) return n;
        return em;
      }
    }
  }
  return d.isNotEmpty ? d : 'User';
}

String _teamRowShiftLine(
  AttendanceReconciliation row,
  List<WorkShift> shifts,
  List<UserShiftTiming>? timings,
) {
  final uid = row.effectiveApplicantUserId.trim();
  final em = row.user?.email.trim();
  if (timings != null) {
    for (final t in timings) {
      if (uid.isNotEmpty && attendanceUserIdsEqual(t.user.id, uid)) {
        return t.timingLine;
      }
    }
    if (em != null && em.isNotEmpty) {
      for (final t in timings) {
        if (t.user.email.trim().toLowerCase() == em.toLowerCase()) {
          return t.timingLine;
        }
      }
    }
  }
  final fromLocal = WorkShift.resolveForApplicant(
    shifts: shifts,
    embeddedUser: row.user,
    applicantUserId: row.effectiveApplicantUserId,
  );
  return fromLocal?.timingDisplayLine ?? 'No shift assigned';
}

/// Team queue tab inside [AttendanceHubPage]: pending late-reconciliation requests (JWT admin or
/// Attendance RBAC `admin`).
class AttendanceTeamReconciliationTab extends ConsumerStatefulWidget {
  const AttendanceTeamReconciliationTab({super.key});

  @override
  ConsumerState<AttendanceTeamReconciliationTab> createState() =>
      _AttendanceTeamReconciliationTabState();
}

class _AttendanceTeamReconciliationTabState
    extends ConsumerState<AttendanceTeamReconciliationTab> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref
          .read(attendanceReconciliationProvider.notifier)
          .loadTeamQueue(status: 'pending');
      ref.read(userShiftTimingsProvider.future);
    });
  }

  Future<void> _refresh() async {
    ref.invalidate(attendanceWeekRollupProvider);
    ref.invalidate(userProfileShiftProvider);
    ref.invalidate(userShiftTimingsProvider);
    await Future.wait([
      ref
          .read(attendanceReconciliationProvider.notifier)
          .loadTeamQueue(status: 'pending', refresh: true),
      ref.read(attendanceProvider.notifier).loadToday(),
      ref.read(shiftProvider.notifier).loadShifts(),
      ref.read(userShiftTimingsProvider.future),
      ref.read(attendanceWeekRollupProvider.future),
    ]);
  }

  Future<void> _review(
    AttendanceReconciliation row,
    String status,
  ) async {
    final noteCtrl = TextEditingController();
    try {
      final timings = ref.read(userShiftTimingsProvider).valueOrNull;
      final ok = await showBlurDialog<bool>(
        context: context,
        builder: (ctx) {
          final textPrimary = AppThemeColors.textPrimaryColor(ctx);
          return AlertDialog(
            title: Text(
              status == 'approved' ? 'Approve request' : 'Reject request',
              style: TextStyle(color: textPrimary),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  _teamRowDisplayName(row, timings),
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  row.reason,
                  style: TextStyle(
                    color: AppThemeColors.textSecondaryColor(ctx),
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  scrollPadding: EdgeInsets.only(
                    bottom: MediaQuery.viewInsetsOf(context).bottom + 180,
                  ),
                  onTapOutside: (_) =>
                      FocusManager.instance.primaryFocus?.unfocus(),
                  controller: noteCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Note (optional)',
                    border: OutlineInputBorder(),
                  ),
                  maxLines: 2,
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(status == 'approved' ? 'Approve' : 'Reject'),
              ),
            ],
          );
        },
      );
      if (ok != true || !mounted) return;
      await ref.read(attendanceReconciliationProvider.notifier).review(
            reconciliationId: row.id,
            status: status,
            reviewNote: noteCtrl.text,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              status == 'approved' ? 'Approved' : 'Rejected',
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Could not update request'),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    } finally {
      noteCtrl.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(attendanceReconciliationProvider);
    final shifts = ref.watch(shiftProvider).shifts;
    final timings = ref.watch(userShiftTimingsProvider).valueOrNull;
    final dark = context.themeDark;
    final textPrimary = AttendanceCardTone.title(dark);
    final textSecondary = AttendanceCardTone.subtitle(dark);
    ref.listen(attendanceReconciliationProvider, (prev, next) {
      if (next.error != null &&
          prev?.error != next.error &&
          next.items.isNotEmpty &&
          mounted) {
        showRefreshErrorSnackBar(context, next.error!);
        ref.read(attendanceReconciliationProvider.notifier).clearError();
      }
    });

    return AsyncScreenView(
      isLoading: state.isLoading && state.items.isEmpty,
      isRefreshing: state.isRefreshing,
      hasCachedData: state.items.isNotEmpty,
      error: state.error,
      isEmpty: state.items.isEmpty,
      onRetry: () => ref
          .read(attendanceReconciliationProvider.notifier)
          .loadTeamQueue(status: 'pending'),
      emptyTitle: 'No pending requests',
      emptySubtitle: 'Late reconciliation requests will appear here',
      emptyIcon: Icons.fact_check_outlined,
      content: RefreshIndicator(
        onRefresh: _refresh,
        child: FadeInContent(
          child: ListView.builder(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: AppThemeColors.pagePaddingAll,
            itemCount: state.items.length,
            itemBuilder: (context, i) {
              final row = state.items[i];
              final date = row.attendanceDate?.trim() ?? '';
              final shift = _teamRowShiftLine(row, shifts, timings);
              final meta = [
                if (date.isNotEmpty) date,
                shift,
              ].join(' · ');
              final busy = state.isLoading || state.isRefreshing;
              return CRMCard(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.fromLTRB(12, 10, 8, 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _teamRowDisplayName(row, timings),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: textPrimary,
                            ),
                          ),
                        ),
                        const AppSemanticPill(
                          label: 'Pending',
                          tone: AppSemanticTone.warning,
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      meta,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: textSecondary),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      row.reason,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.3,
                        color: textPrimary,
                      ),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: busy
                              ? null
                              : () => _review(row, 'rejected'),
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            foregroundColor: Theme.of(context).colorScheme.error,
                          ),
                          child: const Text('Reject'),
                        ),
                        TextButton(
                          onPressed: busy
                              ? null
                              : () => _review(row, 'approved'),
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                          ),
                          child: const Text('Approve'),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
