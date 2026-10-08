import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/rbac_page_keys.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../../core/theme/design_tokens.dart';
import '../../../core/theme/app_page_transitions.dart';
import '../../../data/models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/rbac_provider.dart'
    show rbacMeProvider, leaveManagementElevatedProvider;
import '../../providers/leave_provider.dart';
import '../../providers/user_provider.dart';
import '../../../data/models/leave_model.dart';
import '../../../core/utils/async_load_helper.dart';
import '../../widgets/searchable_dropdown.dart';
import '../../widgets/themed_panel.dart';
import '../../widgets/status_badge.dart';
import '../../widgets/list_page_state.dart';
import '../../widgets/loading_widget.dart';
import '../../widgets/ops/ops.dart';
import 'leave_apply_page.dart';
import 'leave_balances_page.dart';
import 'leave_detail_page.dart';
import 'leave_hr_admin_page.dart';
import 'leave_module_flags.dart';

class LeaveListPage extends ConsumerStatefulWidget {
  const LeaveListPage({super.key});

  @override
  ConsumerState<LeaveListPage> createState() => _LeaveListPageState();
}

class _LeaveListPageState extends ConsumerState<LeaveListPage> {
  /// Null until the person picker is changed. Apply then keeps any saved ids.
  String? _pickedUserId;
  bool _personTouched = false;

  @override
  void initState() {
    super.initState();
    if (kLeaveModuleComingSoon) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(leaveProvider.notifier).bootstrapList();
      ref.read(usersProvider.notifier).loadUsers();
    });
  }

  String _fmtDay(DateTime d) {
    final x = d.toLocal();
    return '${x.year}-${x.month.toString().padLeft(2, '0')}-${x.day.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    if (kLeaveModuleComingSoon) {
      return _buildComingSoon(context);
    }

    final state = ref.watch(leaveProvider);
    final usersState = ref.watch(usersProvider);
    final leaveElevated = ref.watch(leaveManagementElevatedProvider);
    final jwtAdmin = ref.watch(isAdminProvider);
    final me = ref.watch(rbacMeProvider);
    final hasHrModule = me?.hasNav(RbacPageKey.hr) ?? false;
    final showHrAdminEntry = jwtAdmin || hasHrModule;
    final textPrimary = AppThemeColors.textPrimaryColor(context);
    final textSecondary = AppThemeColors.textSecondaryColor(context);
    final borderColor = AppThemeColors.borderColor(context);
    final cardFill = AppThemeColors.cardColor(context);
    final primary = Theme.of(context).colorScheme.primary;

    final showTeamChip =
        leaveElevated || (state.reportingInfo?.isReportingManager ?? false);
    final showAllChip = leaveElevated;

    final canOpenLeaveDetail =
        state.scope == LeaveListScope.mine ||
        (state.scope == LeaveListScope.all && leaveElevated) ||
        (state.scope == LeaveListScope.team && leaveElevated);

    ref.listen(leaveProvider, (prev, next) {
      if (next.error != null &&
          prev?.error != next.error &&
          next.leaves.isNotEmpty &&
          context.mounted) {
        showRefreshErrorSnackBar(context, next.error!);
        ref.read(leaveProvider.notifier).clearError();
      }
    });

    return OpsModuleScaffold(
      atmosphere: ModuleKind.leave,
      title: 'Leave',
      subtitle: 'Requests & balances',
      heroTrailing: PopupMenuButton<String>(
        icon: Icon(
          Icons.more_vert,
          color: ModuleAtmosphere.of(
            ModuleKind.leave,
            scheme: Theme.of(context).colorScheme,
          ).onHero,
        ),
        onSelected: (value) {
          if (value == 'balances') {
            Navigator.push<void>(
              context,
              AppPageRoute<void>(
                builder: (_) => const LeaveBalancesPage(),
              ),
            );
          } else if (value == 'hr_admin' && showHrAdminEntry) {
            Navigator.push<void>(
              context,
              AppPageRoute<void>(
                builder: (_) => const LeaveHrAdminPage(),
              ),
            );
          }
        },
        itemBuilder: (context) => [
          const PopupMenuItem(
            value: 'balances',
            child: Text('Leave balances'),
          ),
          if (showHrAdminEntry)
            const PopupMenuItem(
              value: 'hr_admin',
              child: Text('HR: types, weekends, holidays'),
            ),
        ],
      ),
      onFabPressed: () async {
        await showOpsFormSheet<void>(
          context: context,
          builder: (_) => const LeaveApplyPage(),
        );
      },
      fabTooltip: 'Apply for leave',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _LeaveBalanceStrip(
            balances: state.myBalances,
            loading: state.balancesLoading,
            error: state.balancesError,
            textSecondary: textSecondary,
            onRefresh: () =>
                ref.read(leaveProvider.notifier).loadMyBalances(),
          ),
          if (showTeamChip || showAllChip)
            Padding(
              padding: AppThemeColors.listPagePaddingTightTop,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    ChoiceChip(
                      label: const Text('Mine'),
                      selected: state.scope == LeaveListScope.mine,
                      onSelected: (_) => ref
                          .read(leaveProvider.notifier)
                          .setScope(LeaveListScope.mine),
                      selectedColor: primary.withValues(alpha: 0.25),
                      labelStyle: TextStyle(
                        color: state.scope == LeaveListScope.mine
                            ? primary
                            : textPrimary,
                        fontWeight: state.scope == LeaveListScope.mine
                            ? FontWeight.w600
                            : FontWeight.w400,
                      ),
                    ),
                    if (showTeamChip) ...[
                      const SizedBox(width: 8),
                      ChoiceChip(
                        label: Text(
                          state.reportingInfo != null &&
                                  state.reportingInfo!.teamSize > 0
                              ? 'Team (${state.reportingInfo!.teamSize})'
                              : 'Team',
                        ),
                        selected: state.scope == LeaveListScope.team,
                        onSelected: (_) => ref
                            .read(leaveProvider.notifier)
                            .setScope(LeaveListScope.team),
                        selectedColor: primary.withValues(alpha: 0.25),
                        labelStyle: TextStyle(
                          color: state.scope == LeaveListScope.team
                              ? primary
                              : textPrimary,
                          fontWeight: state.scope == LeaveListScope.team
                              ? FontWeight.w600
                              : FontWeight.w400,
                        ),
                      ),
                    ],
                    if (showAllChip) ...[
                      const SizedBox(width: 8),
                      ChoiceChip(
                        label: const Text('All'),
                        selected: state.scope == LeaveListScope.all,
                        onSelected: (_) => ref
                            .read(leaveProvider.notifier)
                            .setScope(LeaveListScope.all),
                        selectedColor: primary.withValues(alpha: 0.25),
                        labelStyle: TextStyle(
                          color: state.scope == LeaveListScope.all
                              ? primary
                              : textPrimary,
                          fontWeight: state.scope == LeaveListScope.all
                              ? FontWeight.w600
                              : FontWeight.w400,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          if (state.scope == LeaveListScope.all && leaveElevated)
            Padding(
              padding: AppThemeColors.listPagePaddingTightTop,
              child: Container(
                decoration: BoxDecoration(
                  color: cardFill,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: borderColor),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Filter all leaves',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: textPrimary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          OutlinedButton(
                            onPressed: () async {
                              final initial =
                                  state.adminAllFilters.startDate ??
                                  DateTime.now();
                              final d = await showDatePicker(
                                context: context,
                                initialDate: initial,
                                firstDate: DateTime(2000),
                                lastDate: DateTime(2100),
                              );
                              if (d != null && context.mounted) {
                                ref
                                    .read(leaveProvider.notifier)
                                    .patchAdminAllFilters(startDate: d);
                              }
                            },
                            child: Text(
                              state.adminAllFilters.startDate == null
                                  ? 'Start date'
                                  : 'From ${_fmtDay(state.adminAllFilters.startDate!)}',
                            ),
                          ),
                          OutlinedButton(
                            onPressed: () async {
                              final initial =
                                  state.adminAllFilters.endDate ??
                                  DateTime.now();
                              final d = await showDatePicker(
                                context: context,
                                initialDate: initial,
                                firstDate: DateTime(2000),
                                lastDate: DateTime(2100),
                              );
                              if (d != null && context.mounted) {
                                ref
                                    .read(leaveProvider.notifier)
                                    .patchAdminAllFilters(endDate: d);
                              }
                            },
                            child: Text(
                              state.adminAllFilters.endDate == null
                                  ? 'End date'
                                  : 'To ${_fmtDay(state.adminAllFilters.endDate!)}',
                            ),
                          ),
                          TextButton(
                            onPressed: () {
                              ref
                                  .read(leaveProvider.notifier)
                                  .patchAdminAllFilters(
                                    clearStart: true,
                                    clearEnd: true,
                                  );
                            },
                            child: const Text('Clear dates'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Builder(
                        builder: (context) {
                          final storedIds = state.adminAllFilters.userIds
                              .split(',')
                              .map((s) => s.trim())
                              .where((s) => s.isNotEmpty)
                              .toList();
                          final displayId = _personTouched
                              ? _pickedUserId
                              : (storedIds.isEmpty ? null : storedIds.first);
                          User? selectedPerson;
                          for (final user in usersState.users) {
                            if (user.id == displayId) {
                              selectedPerson = user;
                              break;
                            }
                          }
                          return SearchableDropdown<User>(
                            items: usersState.users,
                            value: selectedPerson,
                            hintText: 'All people',
                            labelText: 'Person',
                            isLoading: usersState.isLoading,
                            dropdownColor: cardFill,
                            textColor: textPrimary,
                            hintColor: textSecondary,
                            itemLabelBuilder: (u) => u.name,
                            onChanged: (user) {
                              setState(() {
                                _personTouched = true;
                                _pickedUserId = user?.id;
                              });
                            },
                          );
                        },
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          FilledButton(
                            onPressed: () {
                              final userIds = _personTouched
                                  ? (_pickedUserId ?? '')
                                  : state.adminAllFilters.userIds;
                              ref
                                  .read(leaveProvider.notifier)
                                  .patchAdminAllFilters(userIds: userIds);
                              ref
                                  .read(leaveProvider.notifier)
                                  .applyAdminAllFiltersAndReload();
                            },
                            child: const Text('Apply'),
                          ),
                          const SizedBox(width: 8),
                          TextButton(
                            onPressed: () {
                              setState(() {
                                _personTouched = false;
                                _pickedUserId = null;
                              });
                              ref
                                  .read(leaveProvider.notifier)
                                  .clearAdminAllFilters();
                              ref.read(leaveProvider.notifier).loadLeaves();
                            },
                            child: const Text('Reset filters'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          Expanded(
            child: AsyncScreenView(
              isLoading: state.isLoading,
              isRefreshing: state.isRefreshing,
              hasCachedData: state.leaves.isNotEmpty,
              error: state.error,
              isEmpty: state.leaves.isEmpty,
              onRetry: () => ref.read(leaveProvider.notifier).loadLeaves(refresh: true),
              emptyTitle: 'No leave requests here',
              emptySubtitle: 'Try another tab or tap Apply',
              emptyIcon: Icons.event_busy_outlined,
              emptyButtonText: 'Apply for leave',
              onEmptyAction: () {
                showOpsFormSheet<void>(
                  context: context,
                  builder: (_) => const LeaveApplyPage(),
                );
              },
              content: RefreshIndicator(
                onRefresh: () async {
                  await ref.read(leaveProvider.notifier).loadReportingInfo();
                  await ref.read(leaveProvider.notifier).loadLeaves(refresh: true);
                },
                child: state.leaves.isEmpty
                    ? ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: [
                          SizedBox(
                            height: MediaQuery.sizeOf(context).height * 0.25,
                          ),
                        ],
                      )
                    : FadeInContent(
                        child: ListView.builder(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: AppThemeColors.listPagePaddingFab,
                          itemCount: state.leaves.length,
                          itemBuilder: (context, i) {
                            final entry = state.leaves[i];
                            final isTeam = state.scope == LeaveListScope.team;
                            final showTeamActions = isTeam && entry.isPending;
                            return _LeaveTile(
                              entry: entry,
                              staggerIndex: i,
                              showApplicant: state.scope != LeaveListScope.mine,
                              onTileTap: canOpenLeaveDetail
                                  ? () {
                                      Navigator.push<void>(
                                        context,
                                        AppPageRoute<void>(
                                          builder: (_) =>
                                              LeaveDetailPage(leaveId: entry.id),
                                        ),
                                      );
                                    }
                                  : null,
                              onApprove: showTeamActions
                                  ? () => _confirmApproveTeam(context, entry.id)
                                  : null,
                              onReject: showTeamActions
                                  ? () => _confirmRejectTeam(context, entry.id)
                                  : null,
                            );
                          },
                        ),
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmApproveTeam(BuildContext context, String leaveId) async {
    final ok = await showOpsConfirmDialog(
      context: context,
      title: 'Approve leave',
      message: 'Approve this leave request?',
      confirmLabel: 'Approve',
    );
    if (ok != true || !context.mounted) return;
    try {
      await ref.read(leaveProvider.notifier).approveLeave(leaveId);
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Leave approved')));
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    }
  }

  Future<void> _confirmRejectTeam(BuildContext context, String leaveId) async {
    final controller = TextEditingController();
    final submitted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Reject leave'),
        content: TextField(
          scrollPadding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom + 180,
          ),
          onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
          controller: controller,
          decoration: const InputDecoration(
            labelText: 'Reason',
            hintText: 'Why is this request rejected?',
          ),
          maxLines: 3,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Reject'),
          ),
        ],
      ),
    );
    final reason = controller.text.trim();
    controller.dispose();
    if (submitted != true || !context.mounted) return;
    if (reason.isEmpty) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a rejection reason')),
      );
      return;
    }
    try {
      await ref.read(leaveProvider.notifier).rejectLeave(leaveId, reason);
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Leave rejected')));
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    }
  }

  Widget _buildComingSoon(BuildContext context) {
    final textPrimary = AppThemeColors.textPrimaryColor(context);
    final textSecondary = AppThemeColors.textSecondaryColor(context);

    return OpsModuleScaffold(
      atmosphere: ModuleKind.leave,
      title: 'Leave',
      subtitle: 'Coming soon',
      body: Center(
        child: Padding(
          padding: AppThemeColors.pagePaddingAll,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.event_available_outlined,
                size: 64,
                color: textSecondary,
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Coming soon',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: textPrimary,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Leave management will be available soon.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 15, color: textSecondary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LeaveTile extends StatelessWidget {
  const _LeaveTile({
    required this.entry,
    required this.staggerIndex,
    required this.showApplicant,
    this.onTileTap,
    this.onApprove,
    this.onReject,
  });

  final LeaveEntry entry;
  final int staggerIndex;
  final bool showApplicant;
  final VoidCallback? onTileTap;
  final VoidCallback? onApprove;
  final VoidCallback? onReject;

  String _dateRange() {
    final a = entry.startDate;
    final b = entry.endDate;
    if (a == null && b == null) return '—';
    if (a != null && b != null) {
      if (a.year == b.year && a.month == b.month && a.day == b.day) {
        return _fmt(a);
      }
      return '${_fmt(a)} → ${_fmt(b)}';
    }
    return _fmt(a ?? b!);
  }

  String _fmt(DateTime d) {
    final x = d.toLocal();
    return '${x.year}-${x.month.toString().padLeft(2, '0')}-${x.day.toString().padLeft(2, '0')}';
  }

  /// Prefer working days; otherwise total days; half-day hint if counts missing.
  String? _daysSummaryLine() {
    final w = entry.workingDays;
    final t = entry.totalDays;
    if (w != null) {
      return _formatDaysCount(w, working: true);
    }
    if (t != null) {
      return _formatDaysCount(t, working: false);
    }
    if (entry.isHalfDay == true) {
      return '0.5 day';
    }
    return null;
  }

  String _formatDaysCount(num n, {required bool working}) {
    final d = n.toDouble();
    final suffix = working ? ' working' : '';
    if (d == 0.5) return '0.5$suffix day';
    if (d == 1) return '1$suffix day';
    if (d == d.roundToDouble()) {
      return '${d.round()}$suffix days';
    }
    return '$n$suffix days';
  }

  bool get _isAdditionalLeave {
    final v = entry.additionalLeaveDays;
    return v != null && v.toDouble() > 0;
  }

  String _formatAdditionalDays(num n) {
    final d = n.toDouble();
    if (d == 1) return '1 day';
    if (d == d.roundToDouble()) return '${d.round()} days';
    return '$d days';
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final daysLine = _daysSummaryLine();
    final subtitleParts = <String>[
      if (showApplicant &&
          entry.userName != null &&
          entry.userName!.isNotEmpty)
        entry.userName!,
      _dateRange(),
      if (entry.isHalfDay == true) 'Half day',
      ?daysLine,
      if (_isAdditionalLeave)
        'Additional ${_formatAdditionalDays(entry.additionalLeaveDays!)}',
    ];

    final canReview = onApprove != null && onReject != null;
    return OpsListCard(
      staggerIndex: staggerIndex,
      title: entry.leaveTypeName ?? entry.leaveTypeId ?? 'Leave request',
      subtitle: subtitleParts.isEmpty ? null : subtitleParts.join(' · '),
      leading: OpsListCard.iconChip(
        context,
        icon: Icons.event_available_outlined,
        color: primary,
      ),
      trailing: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          StatusBadge(status: entry.status, type: 'leave', compact: true),
          if (canReview)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextButton(
                  onPressed: onReject,
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    foregroundColor: Theme.of(context).colorScheme.error,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text('Reject'),
                ),
                TextButton(
                  onPressed: onApprove,
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text('Approve'),
                ),
              ],
            ),
        ],
      ),
      onTap: onTileTap,
      showChevron: !canReview,
    );
  }
}

String _balanceLabel(String? name, bool dense) {
  final label = (name == null || name.trim().isEmpty) ? 'Leave' : name.trim();
  if (!dense) return label;
  final word = label.split(RegExp(r'\s+')).first;
  return word.isEmpty ? label : word;
}

class _LeaveBalanceStrip extends StatelessWidget {
  const _LeaveBalanceStrip({
    required this.balances,
    required this.loading,
    required this.error,
    required this.textSecondary,
    required this.onRefresh,
  });

  final List<LeaveBalanceRow> balances;
  final bool loading;
  final String? error;
  final Color textSecondary;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final refresh = loading
        ? const SizedBox(
            width: 32,
            height: 32,
            child: Padding(
              padding: EdgeInsets.all(8),
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          )
        : IconButton(
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            icon: const Icon(Icons.refresh_rounded, size: 18),
            tooltip: 'Refresh balances',
            color: textSecondary,
            onPressed: onRefresh,
          );

    final dense = balances.length > 3;
    final meters = [
      for (var i = 0; i < balances.length; i++)
        OpsBalanceMeter(
          label: _balanceLabel(balances[i].leaveTypeName, dense),
          remaining: balances[i].remainingDays ?? balances[i].balance,
          credited: balances[i].creditedDays ?? balances[i].balance,
          extra: balances[i].additionalOutstandingDays,
          accentIndex: i,
          dense: dense,
        ),
    ];

    return Padding(
      padding: AppThemeColors.pagePaddingTop,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ThemedPanel(
            borderRadius: AppRadius.lg,
            padding: const EdgeInsets.fromLTRB(8, 6, 4, 8),
            child: balances.isEmpty
                ? Row(
                    children: [
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(left: 6),
                          child: Text(
                            error ??
                                'No balances on file yet. HR can allocate days (menu → Leave balances).',
                            style: TextStyle(
                              fontSize: 13,
                              color: error == null
                                  ? textSecondary
                                  : AppThemeColors.errorForeground(context),
                              height: 1.35,
                            ),
                          ),
                        ),
                      ),
                      refresh,
                    ],
                  )
                : Row(
                    children: [
                      for (var i = 0; i < meters.length; i++)
                        Expanded(child: meters[i]),
                      refresh,
                    ],
                  ),
          ),
          if (balances.isNotEmpty && error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8, left: 4),
              child: Text(
                error!,
                style: TextStyle(
                  fontSize: 13,
                  color: AppThemeColors.errorForeground(context),
                  height: 1.3,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
