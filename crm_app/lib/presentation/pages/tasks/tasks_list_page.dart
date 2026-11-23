import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../../core/theme/design_tokens.dart';
import '../../../core/theme/app_page_transitions.dart';
import '../../../data/models/user_model.dart';
import '../../../data/models/task_model.dart';
import '../../../core/constants/rbac_page_keys.dart';
import '../../providers/rbac_prefetch.dart';
import '../../providers/rbac_provider.dart'
    show rbacModuleAdminProvider, rbacMeProvider;
import '../../providers/task_provider.dart';
import '../../providers/user_provider.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/crm_card.dart';
import '../../widgets/status_badge.dart';
import '../../widgets/loading_widget.dart';
import '../../widgets/error_widget.dart' as app_widgets;
import '../../widgets/searchable_dropdown.dart';
import '../../widgets/app_search_filter_bar.dart';
import '../../widgets/floating_pill_nav.dart';
import '../../widgets/ops/ops.dart';
import 'task_detail_page.dart';

class TasksListPage extends ConsumerStatefulWidget {
  const TasksListPage({super.key});

  @override
  ConsumerState<TasksListPage> createState() => _TasksListPageState();
}

class _TasksListPageState extends ConsumerState<TasksListPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(_onTaskTabChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(tasksProvider.notifier).loadTasks();
      prefetchCrmLookupData(ref, ref.read(rbacMeProvider));
    });
  }

  void _onTaskTabChanged() {
    if (_tabController.indexIsChanging) return;
    const statuses = ['pending', 'in_progress', null];
    ref.read(tasksProvider.notifier).setStatusFilter(
      statuses[_tabController.index],
    );
  }

  @override
  void dispose() {
    _searchFocusNode.unfocus();
    _tabController.removeListener(_onTaskTabChanged);
    _tabController.dispose();
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  void _dismissKeyboard() {
    _searchFocusNode.unfocus();
    FocusManager.instance.primaryFocus?.unfocus();
  }

  Future<void> _openPage(Widget page) async {
    _dismissKeyboard();
    await Navigator.push(context, AppPageRoute(builder: (_) => page));
    if (mounted) _dismissKeyboard();
  }

  @override
  Widget build(BuildContext context) {
    final tasksState = ref.watch(tasksProvider);
    final isAdmin = ref.watch(rbacModuleAdminProvider(RbacPageKey.tasks));
    final currentUserId = ref.watch(currentUserIdProvider);
    final userFilteredTasks = ref.watch(userFilteredTasksProvider);

    final tabInk = ModuleAtmosphere.pageInk(
      ModuleKind.tasks,
      Theme.of(context).brightness,
    );

    return OpsModuleScaffold(
      atmosphere: ModuleKind.tasks,
      title: 'Tasks',
      subtitle: 'Follow-ups & to-dos',
      onFabPressed: () => showOpsFormSheet(
        context: context,
        builder: (_) => const TaskFormPage(),
      ),
      fabTooltip: 'Add task',
      heroTrailing: AppSearchFilterBar(
        controller: _searchController,
        focusNode: _searchFocusNode,
        hintText: 'Search tasks...',
        padding: EdgeInsets.zero,
        onChanged: (value) {
          setState(() {});
          ref.read(tasksProvider.notifier).setSearchQuery(value);
        },
        onClear: () {
          _searchController.clear();
          ref.read(tasksProvider.notifier).setSearchQuery(null);
          setState(() {});
        },
        onFilterTap: isAdmin ? () => _showFilterDialog(context) : null,
      ),
      heroBottom: TabBar(
            controller: _tabController,
            isScrollable: false,
            padding: EdgeInsets.zero,
            automaticIndicatorColorAdjustment: false,
            labelColor: tabInk,
            unselectedLabelColor: tabInk.withValues(alpha: 0.58),
            indicatorColor: tabInk,
            indicatorSize: TabBarIndicatorSize.label,
            dividerColor: Colors.transparent,
            tabs: const [
              Tab(text: 'Pending'),
              Tab(text: 'In progress'),
              Tab(text: 'All'),
            ],
          ),
      body: TabBarView(
              controller: _tabController,
              children: [
                _buildTasksList(
                  tasksState,
                  'pending',
                  userFilteredTasks,
                  isAdmin,
                  currentUserId,
                ),
                _buildTasksList(
                  tasksState,
                  'in_progress',
                  userFilteredTasks,
                  isAdmin,
                  currentUserId,
                ),
                _buildTasksList(
                  tasksState,
                  null,
                  userFilteredTasks,
                  isAdmin,
                  currentUserId,
                ),
              ],
            ),
    );
  }

  Widget _buildTasksList(
    TasksState state,
    String? status,
    List<Task> userTasks,
    bool isAdmin,
    String? currentUserId,
  ) {
    final textTertiary = AppThemeColors.textTertiaryColor(context);

    if (state.isLoading && state.tasks.isEmpty) {
      return const ListSkeletonLoader(
        itemCount: 8,
        padding: AppThemeColors.pagePaddingHorizontal,
      );
    }

    if (state.error != null && state.tasks.isEmpty) {
      return app_widgets.ErrorWidget(
        message: state.error!,
        onRetry: () => ref.read(tasksProvider.notifier).loadTasks(),
      );
    }

    // Use all tasks as base - filtering will be applied locally
    var tasks = state.tasks;

    // Apply user role filtering (admin sees all, regular users see only their assigned tasks)
    if (!isAdmin && currentUserId != null) {
      tasks = tasks.where((t) => t.assignToUserId == currentUserId).toList();
    }

    // Apply search filter locally
    if (state.searchQuery != null && state.searchQuery!.isNotEmpty) {
      final query = state.searchQuery!.toLowerCase();
      tasks = tasks.where((t) {
        final taskNameMatch = t.title.toLowerCase().contains(query);
        final companyNameMatch =
            t.company?.name.toLowerCase().contains(query) ?? false;
        return taskNameMatch || companyNameMatch;
      }).toList();
    }

    // Apply assignee filter locally
    if (state.assignToUserIdFilter != null &&
        state.assignToUserIdFilter!.isNotEmpty) {
      tasks = tasks
          .where((t) => t.assignToUserId == state.assignToUserIdFilter)
          .toList();
    }

    // Apply date range filter locally
    if (state.startDate != null || state.endDate != null) {
      tasks = tasks.where((t) {
        if (t.dueDatetime == null) return false;
        final taskDate = DateTime(
          t.dueDatetime!.year,
          t.dueDatetime!.month,
          t.dueDatetime!.day,
        );
        if (state.startDate != null) {
          final start = DateTime(
            state.startDate!.year,
            state.startDate!.month,
            state.startDate!.day,
          );
          if (taskDate.isBefore(start)) return false;
        }
        if (state.endDate != null) {
          final end = DateTime(
            state.endDate!.year,
            state.endDate!.month,
            state.endDate!.day,
          );
          if (taskDate.isAfter(end)) return false;
        }
        return true;
      }).toList();
    }

    if (status != null) {
      tasks = tasks.where((t) => t.status == status).toList();
    }

    if (tasks.isEmpty) {
      return app_widgets.EmptyStateWidget(
        title: 'No tasks found',
        subtitle: status == null
            ? 'Create your first task'
            : 'No ${_taskTabLabel(status)} tasks yet',
        icon: Icons.task_alt,
        buttonText: 'Add Task',
        onButtonPressed: () => showOpsFormSheet(
          context: context,
          builder: (_) => const TaskFormPage(),
        ),
      );
    }

    Widget listBody = RefreshIndicator(
      onRefresh: () => ref.read(tasksProvider.notifier).loadTasks(),
      child: ListView.builder(
        padding: AppThemeColors.listPagePadding.copyWith(
          bottom: opsPageWasPushed(context)
              ? 96
              : shellNavTop(context) +
                  12 +
                  AppSizes.fabSize +
                  AppSpacing.md,
        ),
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: tasks.length,
        itemBuilder: (context, index) {
          final task = tasks[index];
          final overdueLane = task.isOverdue;
          final dark = Theme.of(context).brightness == Brightness.dark;
          final warnInk = StatusInk.foreground(dark, StatusTone.bad);
          final company = task.company?.name.trim() ?? '';
          final assignee = task.assignToUser?.name.trim() ?? '';
          final assignBy = task.assignByUser?.name.trim() ?? '';
          final due = task.dueDatetime?.toLocal();
          final dueLabel = due == null
              ? ''
              : DateFormat('MMM d, yyyy').format(due);
          final remaining = task.remainingLabel;
          final pending = task.status == 'pending';
          final finished =
              task.status == 'completed' || task.status == 'cancelled';
          return OpsListCard(
            staggerIndex: index,
            title: task.title,
            titleColor: pending ? warnInk : null,
            strikeTitle: finished,
            detail: _TaskCardFacts(
              dueLabel: dueLabel,
              remaining: remaining,
              overdue: overdueLane,
              company: company,
              assignee: assignee,
              assignBy: assignBy,
              alert: warnInk,
              body: TaskCardInk.body(dark),
              muted: TaskCardInk.meta(dark),
            ),
            leading: overdueLane
                ? Container(
                    width: 32,
                    height: 32,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: StatusInk.background(dark, StatusTone.bad),
                    ),
                    child: Icon(
                      Icons.warning_amber_rounded,
                      color: warnInk,
                      size: 16,
                    ),
                  )
                : OpsListCard.iconChip(
                    context,
                    icon: Icons.task_alt,
                    color: Theme.of(context).colorScheme.primary,
                  ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                StatusBadge(
                  status: task.status,
                  type: 'task',
                  compact: true,
                ),
                if (isAdmin)
                  PopupMenuButton<String>(
                    icon: Icon(Icons.more_vert, color: textTertiary),
                    onSelected: (value) {
                      if (value == 'delete') {
                        _showDeleteConfirmation(context, task);
                      }
                    },
                    itemBuilder: (context) => [
                      PopupMenuItem<String>(
                        value: 'delete',
                        child: Row(
                          children: [
                            Icon(
                              Icons.delete_outline,
                              color: Theme.of(context).colorScheme.error,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Delete',
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.error,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
              ],
            ),
            onTap: () => _openPage(TaskDetailPage(taskId: task.id)),
          );
        },
      ),
    );

    if (state.isRefreshing || (state.isLoading && state.tasks.isNotEmpty)) {
      return Stack(
        alignment: Alignment.topCenter,
        children: [
          listBody,
          const Positioned(
            top: AppSpacing.sm,
            child: InlineRefreshIndicator(),
          ),
        ],
      );
    }

    return listBody;
  }

  String _taskTabLabel(String status) {
    switch (status) {
      case 'pending':
        return 'pending';
      case 'in_progress':
        return 'in progress';
      default:
        return status.replaceAll('_', ' ');
    }
  }

  void _showFilterDialog(BuildContext context) {
    final tasksState = ref.read(tasksProvider);
    final usersState = ref.read(usersProvider);
    final surfaceColor = AppThemeColors.surfaceColor(context);
    final textPrimary = AppThemeColors.textPrimaryColor(context);
    final textSecondary = AppThemeColors.textSecondaryColor(context);
    final primaryColor = Theme.of(context).colorScheme.primary;
    final borderColor = AppThemeColors.borderColor(context);

    String? selectedAssigneeId = tasksState.assignToUserIdFilter;
    DateTime? selectedStartDate = tasksState.startDate;
    DateTime? selectedEndDate = tasksState.endDate;

    showOpsBottomSheet(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => Container(
          padding: EdgeInsets.only(
            left: AppSpacing.md,
            right: AppSpacing.md,
            top: AppSpacing.md,
            bottom: AppSpacing.md + MediaQuery.of(context).viewInsets.bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Filters',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: textPrimary,
                    ),
                  ),
                  GestureDetector(
                    onTap: () {
                      ref.read(tasksProvider.notifier).clearFilters();
                      _searchController.clear();
                      Navigator.pop(context);
                    },
                    child: Text(
                      'Clear All',
                      style: TextStyle(
                        color: primaryColor,
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(height: AppSpacing.md),

              // Assignee Dropdown with Search
              Text(
                'Assigned To',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: textSecondary,
                ),
              ),
              SizedBox(height: AppSpacing.xs),
              Container(
                decoration: BoxDecoration(
                  color: surfaceColor,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: borderColor),
                ),
                child: SearchableDropdown<User>(
                  items: usersState.users,
                  value: selectedAssigneeId != null
                      ? usersState.users
                            .where((u) => u.id == selectedAssigneeId)
                            .firstOrNull
                      : null,
                  hintText: 'Search by name or email...',
                  labelText: '',
                  dropdownColor: surfaceColor,
                  textColor: textPrimary,
                  hintColor: textSecondary,
                  itemLabelBuilder: (user) => '${user.name} (${user.email})',
                  onChanged: (user) {
                    setModalState(() => selectedAssigneeId = user?.id);
                  },
                ),
              ),
              SizedBox(height: AppSpacing.md),

              // Date Range
              Text(
                'Due Date',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: textSecondary,
                ),
              ),
              SizedBox(height: AppSpacing.xs),
              Row(
                children: [
                  Expanded(
                    child: _buildDateButton(
                      context: context,
                      label: 'Start Date',
                      date: selectedStartDate,
                      textPrimary: textPrimary,
                      textSecondary: textSecondary,
                      borderColor: borderColor,
                      surfaceColor: surfaceColor,
                      onTap: () async {
                        final date = await showBlurDatePicker(
                          context: context,
                          initialDate: selectedStartDate ?? DateTime.now(),
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2030),
                        );
                        if (date != null) {
                          setModalState(() => selectedStartDate = date);
                        }
                      },
                      onClear: () =>
                          setModalState(() => selectedStartDate = null),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildDateButton(
                      context: context,
                      label: 'End Date',
                      date: selectedEndDate,
                      textPrimary: textPrimary,
                      textSecondary: textSecondary,
                      borderColor: borderColor,
                      surfaceColor: surfaceColor,
                      onTap: () async {
                        final date = await showBlurDatePicker(
                          context: context,
                          initialDate: selectedEndDate ?? DateTime.now(),
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2030),
                        );
                        if (date != null) {
                          setModalState(() => selectedEndDate = date);
                        }
                      },
                      onClear: () =>
                          setModalState(() => selectedEndDate = null),
                    ),
                  ),
                ],
              ),
              SizedBox(height: AppSpacing.lg),

              // Apply Button
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () {
                    ref
                        .read(tasksProvider.notifier)
                        .setAssigneeFilter(selectedAssigneeId);
                    ref
                        .read(tasksProvider.notifier)
                        .setDateRange(selectedStartDate, selectedEndDate);
                    Navigator.pop(context);
                  },
                  child: const Text('Apply Filters'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDateButton({
    required BuildContext context,
    required String label,
    required DateTime? date,
    required Color textPrimary,
    required Color textSecondary,
    required Color borderColor,
    required Color surfaceColor,
    required VoidCallback onTap,
    required VoidCallback onClear,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: surfaceColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          children: [
            Icon(Icons.calendar_today, size: 18, color: textSecondary),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                date != null ? '${date.day}/${date.month}/${date.year}' : label,
                style: TextStyle(
                  color: date != null ? textPrimary : textSecondary,
                  fontSize: 14,
                ),
              ),
            ),
            if (date != null)
              GestureDetector(
                onTap: onClear,
                child: Icon(Icons.close, size: 18, color: textSecondary),
              )
            else
              Icon(Icons.arrow_drop_down, color: textSecondary),
          ],
        ),
      ),
    );
  }

  Future<void> _showDeleteConfirmation(BuildContext context, Task task) async {
    final cs = Theme.of(context).colorScheme;

    final ok = await showOpsConfirmDialog(
      context: context,
      title: 'Delete Task',
      message:
          'Are you sure you want to delete "${task.title}"? This action cannot be undone.',
      confirmLabel: 'Delete',
      isDestructive: true,
    );
    if (ok != true) return;

    ref.read(tasksProvider.notifier).deleteTask(task.id);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Task deleted successfully'),
        backgroundColor: cs.inverseSurface,
      ),
    );
  }
}

class _TaskCardFacts extends StatelessWidget {
  const _TaskCardFacts({
    required this.dueLabel,
    required this.remaining,
    required this.overdue,
    required this.company,
    required this.assignee,
    required this.assignBy,
    required this.alert,
    required this.body,
    required this.muted,
  });

  final String dueLabel;
  final String? remaining;
  final bool overdue;
  final String company;
  final String assignee;
  final String assignBy;
  final Color alert;
  final Color body;
  final Color muted;

  @override
  Widget build(BuildContext context) {
    final labelStyle = TextStyle(
      color: muted,
      fontSize: 11,
      height: 1.2,
      fontWeight: FontWeight.w500,
    );
    final valueStyle = TextStyle(
      color: muted,
      fontSize: 12,
      height: 1.2,
      fontWeight: FontWeight.w500,
    );
    if (company.isEmpty &&
        dueLabel.isEmpty &&
        remaining == null &&
        assignee.isEmpty &&
        assignBy.isEmpty) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (company.isNotEmpty)
          Text(
            company,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: body,
              fontSize: 12,
              height: 1.2,
              fontWeight: FontWeight.w600,
            ),
          ),
        if (dueLabel.isNotEmpty || remaining != null)
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Row(
              children: [
                SizedBox(width: 32, child: Text('Due', style: labelStyle)),
                if (dueLabel.isNotEmpty)
                  Expanded(
                    child: Text(
                      dueLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: valueStyle,
                    ),
                  )
                else
                  const Spacer(),
                if (remaining != null) ...[
                  const SizedBox(width: 8),
                  Text(
                    remaining!,
                    style: TextStyle(
                      color: overdue ? alert : muted,
                      fontSize: 12,
                      height: 1.2,
                      fontWeight: overdue ? FontWeight.w700 : FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
        if (assignee.isNotEmpty)
          _fact('To', assignee, labelStyle, valueStyle),
        if (assignBy.isNotEmpty && assignBy != assignee)
          _fact('By', assignBy, labelStyle, valueStyle),
      ],
    );
  }

  Widget _fact(
    String label,
    String value,
    TextStyle labelStyle,
    TextStyle valueStyle,
  ) {
    return Padding(
      padding: const EdgeInsets.only(top: 3),
      child: Row(
        children: [
          SizedBox(width: 32, child: Text(label, style: labelStyle)),
          Expanded(
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: valueStyle,
            ),
          ),
        ],
      ),
    );
  }
}
