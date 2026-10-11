import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../../core/theme/design_tokens.dart';
import '../../../data/models/task_model.dart';
import '../../../data/models/user_model.dart';
import '../../../data/repositories/user_repository.dart';
import '../../providers/task_provider.dart';
import '../../providers/company_provider.dart';
import '../../../core/constants/rbac_page_keys.dart';
import '../../../core/theme/app_page_transitions.dart';
import '../../providers/auth_provider.dart';
import '../../providers/rbac_provider.dart';
import '../../providers/user_provider.dart';
import '../../providers/currency_provider.dart';
import '../../widgets/crm_card.dart';
import '../../widgets/loading_widget.dart';
import '../../widgets/status_badge.dart';
import '../../widgets/ops/ops.dart';
import '../../widgets/searchable_dropdown.dart';
import '../../widgets/create_company_dialog.dart';
import '../../widgets/celebration_shell.dart';

// Provider for users
final taskUsersProvider = FutureProvider<List>((ref) async {
  final repository = ref.watch(userRepositoryProvider);
  return repository.getUsers();
});

class TaskDetailPage extends ConsumerStatefulWidget {
  final String taskId;

  const TaskDetailPage({super.key, required this.taskId});

  @override
  ConsumerState<TaskDetailPage> createState() => _TaskDetailPageState();
}

class _TaskDetailPageState extends ConsumerState<TaskDetailPage> {
  late ConfettiController _confettiController;
  bool _celebrating = false;

  @override
  void initState() {
    super.initState();
    _confettiController = ConfettiController(
      duration: const Duration(seconds: 3),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(usersProvider.notifier).loadUsers();
    });
  }

  @override
  void dispose() {
    _confettiController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tasksState = ref.watch(tasksProvider);
    final task = tasksState.tasks
        .where((t) => t.id == widget.taskId)
        .firstOrNull;
    final isAdmin = ref.watch(rbacModuleAdminProvider(RbacPageKey.tasks));

    final textPrimary = AppThemeColors.textPrimaryColor(context);
    final textSecondary = AppThemeColors.textSecondaryColor(context);
    final primaryColor = Theme.of(context).colorScheme.primary;
    final onHero = AppColors.onWash(Theme.of(context).brightness);

    return CelebrationShell(
      celebrating: _celebrating,
      confettiController: _confettiController,
      title: 'Task complete!',
      message: 'Nice work — this task is done.',
      icon: Icons.task_alt_rounded,
      child: OpsModuleScaffold(
      atmosphere: ModuleKind.tasks,
        title: task?.title ?? 'Task',
        subtitle: () {
          final company = task?.company?.name.trim() ?? '';
          return company.isEmpty ? null : company;
        }(),
        heroLeading: IconButton(
          tooltip: 'Back',
          icon: Icon(Icons.arrow_back, color: onHero),
          onPressed: _celebrating
              ? null
              : () {
                  FocusManager.instance.primaryFocus?.unfocus();
                  Navigator.pop(context);
                },
        ),
        heroTrailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isAdmin)
              IconButton(
                tooltip: 'Edit task',
                icon: Icon(Icons.edit_outlined, color: onHero),
                onPressed: () {
                  Navigator.push(
                    context,
                    AppPageRoute(
                      builder: (context) => TaskFormPage(task: task),
                    ),
                  );
                },
              ),
            if (isAdmin)
              IconButton(
                tooltip: 'Delete task',
                icon: Icon(Icons.delete_outline, color: onHero),
                onPressed: task != null
                    ? () => _showDeleteConfirmation(context, task)
                    : null,
              ),
          ],
        ),
        body: task == null
            ? const DetailSkeleton()
            : SingleChildScrollView(
                padding: AppThemeColors.pagePaddingAll,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildSummary(
                      context,
                      task,
                      isAdmin,
                      textPrimary,
                      textSecondary,
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    _sectionLabel(context, 'Activity', textSecondary),
                    const SizedBox(height: AppSpacing.sm),
                    _buildActivityLogSection(
                      context,
                      task,
                      textPrimary,
                      textSecondary,
                      primaryColor,
                    ),
                    const SizedBox(height: AppSpacing.lg),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _sectionLabel(BuildContext context, String label, Color muted) {
    return Text(
      label.toUpperCase(),
      style: TextStyle(
        color: muted,
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.1,
      ),
    );
  }

  Widget _buildSummary(
    BuildContext context,
    Task task,
    bool isAdmin,
    Color textPrimary,
    Color textSecondary,
  ) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final company = task.company?.name.trim() ?? '';
    final assignee = task.assignToUser?.name.trim() ?? '';
    final assignBy = task.assignByUser?.name.trim() ?? '';
    final due = task.dueDatetime?.toLocal();
    final created = task.createdAt?.toLocal();
    final dateFormat = DateFormat('MMM d, yyyy');
    final remaining = task.remainingLabel;
    final lateInk = StatusInk.foreground(dark, StatusTone.bad);
    final note = task.note?.trim() ?? '';
    final dueValue = due == null
        ? 'None'
        : [
            dateFormat.format(due),
            ?remaining,
          ].join('  ·  ');

    return CRMCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final status in const [
                'pending',
                'in_progress',
                'completed',
                'cancelled',
              ])
                _buildStatusButton(
                  context,
                  task,
                  status,
                  textPrimary,
                  isAdmin,
                ),
            ],
          ),
          if (task.status == 'completed' && !isAdmin) ...[
            const SizedBox(height: 8),
            Text(
              'Only an admin can change status after a task is completed.',
              style: TextStyle(color: textSecondary, fontSize: 12, height: 1.35),
            ),
          ],
          const SizedBox(height: 14),
          _FactLine(
            icon: Icons.calendar_today_outlined,
            label: 'Due',
            value: dueValue,
            valueColor: task.isOverdue ? lateInk : null,
          ),
          _FactLine(
            icon: Icons.apartment_rounded,
            label: 'Company',
            value: company.isEmpty ? 'None' : company,
          ),
          _FactLine(
            icon: Icons.person_outline_rounded,
            label: 'Assign to',
            value: assignee.isEmpty ? 'None' : assignee,
          ),
          _FactLine(
            icon: Icons.badge_outlined,
            label: 'Assign by',
            value: assignBy.isEmpty ? 'None' : assignBy,
          ),
          _FactLine(
            icon: Icons.history_rounded,
            label: 'Created',
            value: created == null ? 'None' : dateFormat.format(created),
          ),
          const SizedBox(height: 6),
          Divider(height: 1, color: ModuleCardFace.edge(ModuleKind.tasks, dark)),
          const SizedBox(height: 12),
          Text(
            note.isEmpty ? 'No description.' : note,
            style: TextStyle(
              color: note.isEmpty ? textSecondary : textPrimary,
              fontSize: 14,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _buildActivityLogSection(
    BuildContext context,
    Task task,
    Color textPrimary,
    Color textSecondary,
    Color primaryColor,
  ) {
    final logsAsync = ref.watch(taskLogsProvider(task.id));
    final usersState = ref.watch(usersProvider);
    final nameById = {
      for (final u in usersState.users)
        if (u.id.trim().isNotEmpty) u.id: u.name,
    };
    return logsAsync.when(
          loading: () => const ShimmerCard(height: 120),
          error: (e, _) => CRMCard(
            child: Row(
              children: [
                Icon(
                  Icons.error_outline,
                  color: Theme.of(context).colorScheme.error,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Could not load activity log.',
                    style: TextStyle(color: textSecondary, fontSize: 14),
                  ),
                ),
                TextButton(
                  onPressed: () => ref.invalidate(taskLogsProvider(task.id)),
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
          data: (logs) {
            if (logs.isEmpty) {
              return Text(
                'No activity recorded yet.',
                style: TextStyle(
                  color: textSecondary,
                  fontSize: 14,
                  height: 1.4,
                ),
              );
            }
            return _buildActivityTimeline(
              context,
              logs: logs,
              taskStatus: task.status,
              nameById: nameById,
              textPrimary: textPrimary,
              textSecondary: textSecondary,
              primaryColor: primaryColor,
            );
          },
    );
  }

  static final _activityWhenFormat = DateFormat('MMM d, h:mm a', 'en_US');

  TaskLog? _oldestActivityLog(List<TaskLog> logs) {
    TaskLog? best;
    DateTime? bestTime;
    for (final l in logs) {
      final t = l.createdAt ?? l.updatedAt;
      if (t == null) continue;
      if (bestTime == null || t.isBefore(bestTime)) {
        bestTime = t;
        best = l;
      }
    }
    return best;
  }

  /// When [logs] are newest-first, each entry's `status` is the task state **after** that event.
  /// Walk oldest → newest so we know the state immediately **before** each row (handles
  /// duplicate snapshot statuses on consecutive API rows).
  List<String?> _taskStatusBeforeEachLog(List<TaskLog> logs) {
    final n = logs.length;
    final prev = List<String?>.filled(n, null);
    String? stateAfterOlder;
    for (var i = n - 1; i >= 0; i--) {
      prev[i] = stateAfterOlder;
      final s = logs[i].status?.trim();
      if (s != null && s.isNotEmpty) {
        stateAfterOlder = s;
      }
    }
    return prev;
  }

  Widget _buildActivityTimeline(
    BuildContext context, {
    required List<TaskLog> logs,
    required String taskStatus,
    required Map<String, String> nameById,
    required Color textPrimary,
    required Color textSecondary,
    required Color primaryColor,
  }) {
    final creationRef = _oldestActivityLog(logs) ?? logs.last;
    final creationId = creationRef.id;
    final statusBefore = _taskStatusBeforeEachLog(logs);

    return CRMCard(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      child: Column(
        children: List.generate(logs.length, (index) {
          final log = logs[index];
          return _buildActivityTimelineRow(
                  context,
                  log: log,
                  index: index,
                  logs: logs,
                  creationId: creationId,
                  statusBeforeThisLog: statusBefore[index],
                  taskStatus: taskStatus,
                  nameById: nameById,
                  textPrimary: textPrimary,
                  textSecondary: textSecondary,
                  primaryColor: primaryColor,
          );
        }),
      ),
    );
  }

  Widget _buildActivityTimelineRow(
    BuildContext context, {
    required TaskLog log,
    required int index,
    required List<TaskLog> logs,
    required String creationId,
    required String? statusBeforeThisLog,
    required String taskStatus,
    required Map<String, String> nameById,
    required Color textPrimary,
    required Color textSecondary,
    required Color primaryColor,
  }) {
    var rawNext = log.status?.trim();
    if ((rawNext == null || rawNext.isEmpty) &&
        index == 0 &&
        (log.previousStatus?.trim().isNotEmpty ?? false)) {
      final ts = taskStatus.trim();
      if (ts.isNotEmpty) rawNext = ts;
    }
    final hasStatus = rawNext != null && rawNext.isNotEmpty;
    final nextNorm = rawNext;

    final fromApi = log.previousStatus?.trim();
    final fromChain = statusBeforeThisLog?.trim();
    // Prefer API "previous" only when it actually differs from the new status; some backends
    // echo the same value in both fields, which would hide the timeline arrow.
    String? fromNorm = fromChain;
    if (fromApi != null &&
        fromApi.isNotEmpty &&
        (nextNorm == null || fromApi.toLowerCase() != nextNorm.toLowerCase())) {
      fromNorm = fromApi;
    }
    // When chain/API omit "before", infer from the next-older log row (list is newest-first).
    if ((fromNorm == null || fromNorm.isEmpty) && index + 1 < logs.length) {
      final olderStatus = logs[index + 1].status?.trim();
      if (olderStatus != null && olderStatus.isNotEmpty) {
        fromNorm = olderStatus;
      }
    }

    final isCreation =
        creationId.isNotEmpty && log.id == creationId ||
        (creationId.isEmpty && index == logs.length - 1);
    final hasTransition =
        !isCreation &&
        hasStatus &&
        fromNorm != null &&
        fromNorm.isNotEmpty &&
        nextNorm != null &&
        fromNorm.toLowerCase() != nextNorm.toLowerCase();

    final who = _resolveTaskLogActorName(log, nameById);

    final when = log.createdAt ?? log.updatedAt;
    final whenText = when != null
        ? _activityWhenFormat.format(when.toLocal())
        : '—';

    final sentence = isCreation
        ? '$who created task'
        : hasTransition
            ? '$who · ${taskStatusLogLabel(fromNorm)} → ${taskStatusLogLabel(nextNorm)}'
            : hasStatus && nextNorm != null
                ? '$who · ${taskStatusLogLabel(nextNorm)}'
                : '$who updated task';
    final note = log.note?.trim() ?? '';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 5),
            child: Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: primaryColor,
                shape: BoxShape.circle,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  sentence,
                  style: TextStyle(
                    color: textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    height: 1.3,
                  ),
                ),
                if (note.isNotEmpty && note != sentence)
                  Text(
                    note,
                    style: TextStyle(
                      color: textSecondary,
                      fontSize: 12,
                      height: 1.35,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            whenText,
            style: TextStyle(color: textSecondary, fontSize: 11),
          ),
        ],
      ),
    );
  }

  String _resolveTaskLogActorName(TaskLog log, Map<String, String> nameById) {
    final fromEmbed = log.actorUser?.name.trim();
    if (fromEmbed != null && fromEmbed.isNotEmpty) return fromEmbed;

    final id = log.actorUserId?.trim();
    if (id != null && id.isNotEmpty) {
      final fromMap = nameById[id]?.trim();
      if (fromMap != null && fromMap.isNotEmpty) return fromMap;
    }
    return 'Unknown user';
  }

  String _taskStatusLabel(String status) {
    switch (status) {
      case 'pending':
        return 'Pending';
      case 'in_progress':
        return 'In progress';
      case 'completed':
        return 'Completed';
      case 'cancelled':
        return 'Cancelled';
      default:
        final words = status.split('_').where((w) => w.isNotEmpty);
        if (words.isEmpty) return status;
        return words
            .map((w) => '${w[0].toUpperCase()}${w.substring(1)}')
            .join(' ');
    }
  }

  Widget _buildStatusButton(
    BuildContext context,
    Task task,
    String status,
    Color textPrimary,
    bool isAdmin,
  ) {
    final isSelected = task.status == status;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final mark = ModuleCardFace.mark(ModuleKind.tasks, dark);
    final onMark = mark.computeLuminance() > 0.45
        ? const Color(0xFF16141A)
        : Colors.white;
    final completedLocked = task.status == 'completed' && !isAdmin;
    final isOtherWhileCompleted = completedLocked && status != 'completed';

    return Opacity(
      opacity: isOtherWhileCompleted ? 0.45 : 1,
      child: Container(
        decoration: BoxDecoration(
          color: isSelected
              ? mark
              : ModuleCardFace.fieldFill(ModuleKind.tasks, dark),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected
                ? mark
                : ModuleCardFace.edge(ModuleKind.tasks, dark),
          ),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: isSelected
                ? null
                : () async {
                    if (isOtherWhileCompleted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Only an admin can change the status of a completed task.',
                          ),
                        ),
                      );
                      return;
                    }
                    await ref
                        .read(tasksProvider.notifier)
                        .changeTaskStatus(
                          id: task.id,
                          status: status,
                          isAdmin: isAdmin,
                          actorUserId: ref.read(currentUserIdProvider),
                        );
                    ref.invalidate(taskLogsProvider(task.id));

                    if (!context.mounted) return;
                    if (status == 'completed') {
                      HapticFeedback.mediumImpact();
                      setState(() => _celebrating = true);
                      _confettiController.play();
                      await Future.delayed(const Duration(milliseconds: 2800));
                      if (mounted) setState(() => _celebrating = false);
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'Status updated to ${_taskStatusLabel(status)}',
                          ),
                          backgroundColor: AppThemeColors.successForeground(context),
                          duration: const Duration(seconds: 2),
                        ),
                      );
                    }
                  },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Text(
                _taskStatusLabel(status),
                style: TextStyle(
                  color: isSelected ? onMark : textPrimary,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showDeleteConfirmation(BuildContext context, Task task) {
    final textPrimary = AppThemeColors.textPrimaryColor(context);
    final textSecondary = AppThemeColors.textSecondaryColor(context);
    final cs = Theme.of(context).colorScheme;

    showBlurDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete Task', style: TextStyle(color: textPrimary)),
        content: Text(
          'Are you sure you want to delete "${task.title}"? This action cannot be undone.',
          style: TextStyle(color: textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel', style: TextStyle(color: cs.primary)),
          ),
          TextButton(
            onPressed: () {
              ref.read(tasksProvider.notifier).deleteTask(task.id);
              Navigator.pop(context); // Close dialog
              Navigator.pop(context); // Go back to list
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: const Text('Task deleted successfully'),
                  backgroundColor: cs.inverseSurface,
                ),
              );
            },
            child: Text('Delete', style: TextStyle(color: cs.error)),
          ),
        ],
      ),
    );
  }
}

enum _TaskReminder { off, min15, hour1, day1 }

enum _TaskRepeat { none, daily, weekly, monthly }

class TaskFormPage extends ConsumerStatefulWidget {
  final Task? task;

  const TaskFormPage({super.key, this.task});

  @override
  ConsumerState<TaskFormPage> createState() => _TaskFormPageState();
}

class _TaskFormPageState extends ConsumerState<TaskFormPage> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _titleController;
  late TextEditingController _noteController;
  late TextEditingController _dueDateController;
  String? _selectedCompanyId;
  String? _selectedAssignToUserId;
  bool _isLoading = false;
  DateTime? _selectedDueDate;
  _TaskReminder _reminder = _TaskReminder.off;
  _TaskRepeat _repeat = _TaskRepeat.none;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.task?.title ?? '');
    _noteController = TextEditingController(text: widget.task?.note ?? '');
    _dueDateController = TextEditingController(
      text: widget.task?.dueDatetime != null
          ? _formatDateTime(widget.task!.dueDatetime!)
          : '',
    );
    _selectedDueDate = widget.task?.dueDatetime;
    _selectedCompanyId = widget.task?.companyId;
    _selectedAssignToUserId = widget.task?.assignToUserId;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(companiesProvider.notifier).loadCompanies();
      ref.read(usersProvider.notifier).loadUsers();
      ref.read(currenciesProvider.notifier).loadCurrencies();
    });
  }

  DateTime _remindAt(DateTime due) {
    switch (_reminder) {
      case _TaskReminder.min15:
        return due.subtract(const Duration(minutes: 15));
      case _TaskReminder.hour1:
        return due.subtract(const Duration(hours: 1));
      case _TaskReminder.day1:
        return due.subtract(const Duration(days: 1));
      case _TaskReminder.off:
        return due;
    }
  }

  String _formatDateTime(DateTime dateTime) {
    final hour = dateTime.hour > 12
        ? dateTime.hour - 12
        : (dateTime.hour == 0 ? 12 : dateTime.hour);
    final amPm = dateTime.hour >= 12 ? 'PM' : 'AM';
    final minute = dateTime.minute.toString().padLeft(2, '0');
    return '${dateTime.year}-${dateTime.month.toString().padLeft(2, '0')}-${dateTime.day.toString().padLeft(2, '0')} $hour:$minute $amPm';
  }

  @override
  void dispose() {
    _titleController.dispose();
    _noteController.dispose();
    _dueDateController.dispose();
    super.dispose();
  }

  Future<void> _selectDueDate() async {
    final DateTime? picked = await showBlurDatePicker(
      context: context,
      initialDate: _selectedDueDate ?? DateTime.now(),
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 365 * 5)),
    );
    if (picked != null) {
      if (!mounted) return;
      final TimeOfDay? pickedTime = await showBlurTimePicker(
        context: context,
        initialTime: TimeOfDay.fromDateTime(_selectedDueDate ?? DateTime.now()),
      );

      setState(() {
        final dateTime = pickedTime != null
            ? DateTime(
                picked.year,
                picked.month,
                picked.day,
                pickedTime.hour,
                pickedTime.minute,
              )
            : DateTime(picked.year, picked.month, picked.day);
        _selectedDueDate = dateTime;
        _dueDateController.text = _formatDateTime(dateTime);
      });
    }
  }

  Future<void> _pickCompany() async {
    final companies = ref.read(companiesProvider).companies;
    await showSearchPicker<String>(
      context: context,
      title: 'Company',
      items: companies.map((c) => c.id).toList(),
      selected: _selectedCompanyId,
      itemLabel: (id) =>
          companies.where((c) => c.id == id).firstOrNull?.name ?? '',
      searchHint: 'Search companies',
      addLabel: 'Add company',
      onAdd: () {
        ref.read(usersProvider.notifier).loadUsers();
        _showCreateCompanyDialog(context);
      },
      onSelected: (value) {
        if (!mounted || value == null) return;
        setState(() => _selectedCompanyId = value);
      },
    );
  }

  Future<void> _pickAssignee() async {
    final users = ref.read(usersProvider).users;
    await showSearchPicker<User>(
      context: context,
      title: 'Assign to',
      items: users,
      selected: users.where((u) => u.id == _selectedAssignToUserId).firstOrNull,
      searchHint: 'Search by name or email',
      allowClear: true,
      isSelected: (user) => user.id == _selectedAssignToUserId,
      itemLabel: (user) => '${user.name} (${user.email})',
      onSelected: (user) {
        if (!mounted) return;
        setState(() => _selectedAssignToUserId = user?.id);
      },
    );
  }

  Future<void> _showCreateCompanyDialog(BuildContext context) async {
    final result = await showCreateCompanyDialog(context, ref);
    if (result != null && mounted) {
      setState(() => _selectedCompanyId = result);
    }
  }

  Future<void> _saveTask() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final authState = ref.read(authProvider);
      final currentUserId = authState.user?.id;
      final assignByUserId = currentUserId ?? widget.task?.assignByUserId;

      if (widget.task == null) {
        // Create new task - need companyId and dueDatetime
        if (_selectedCompanyId == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Please select a company')),
          );
          setState(() => _isLoading = false);
          return;
        }

        if (_selectedDueDate == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Please select a due date')),
          );
          setState(() => _isLoading = false);
          return;
        }

        final created = await ref
            .read(tasksProvider.notifier)
            .createTask(
              title: _titleController.text,
              companyId: _selectedCompanyId!,
              dueDatetime: _selectedDueDate!,
              note: _noteController.text.isEmpty ? null : _noteController.text,
              assignByUserId: assignByUserId,
              assignToUserId: _selectedAssignToUserId,
              actorUserId: currentUserId,
            );

        if (!mounted) return;
        if (created == null) {
          final err = ref.read(tasksProvider).error ?? 'Could not create the task';
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
          return;
        }

        if (_reminder != _TaskReminder.off) {
          try {
            await ref.read(tasksProvider.notifier).createTaskReminder(
                  taskId: created.id,
                  remindAt: _remindAt(_selectedDueDate!),
                );
          } catch (_) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Task saved. The reminder could not be set.'),
                ),
              );
              Navigator.pop(context);
            }
            return;
          }
        }
      } else {
        // Update existing task
        await ref
            .read(tasksProvider.notifier)
            .updateTask(
              id: widget.task!.id,
              title: _titleController.text,
              note: _noteController.text.isEmpty ? null : _noteController.text,
              dueDatetime: _selectedDueDate,
              assignToUserId: _selectedAssignToUserId,
              assignByUserId: assignByUserId,
            );
      }

      if (mounted) {
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        // Parse the error message for better user feedback
        String errorMessage = 'Error: $e';

        // Check if it's a validation error or specific error
        if (e.toString().contains('ValidationException') ||
            e.toString().contains('422')) {
          errorMessage = 'Validation error. Please check your input.';
        } else if (e.toString().contains('401')) {
          errorMessage = 'Authentication error. Please log in again.';
        } else if (e.toString().contains('403')) {
          errorMessage = 'You do not have permission to perform this action.';
        } else if (e.toString().contains('500')) {
          errorMessage = 'Server error. Please try again later.';
        }

        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(errorMessage)));
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final onHero = AppColors.onWash(Theme.of(context).brightness);

    return OpsFormScaffold(
      atmosphere: ModuleKind.tasks,
      title: widget.task == null ? 'New Task' : 'Edit Task',
      subtitle: 'Task details',
      submitLabel: 'Save',
      submitLoading: _isLoading,
      onSubmit: _saveTask,
      heroLeading: IconButton(
        tooltip: 'Back',
        icon: Icon(Icons.arrow_back_rounded, color: onHero),
        onPressed: () {
          FocusManager.instance.primaryFocus?.unfocus();
          Navigator.pop(context);
        },
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          shrinkWrap: OpsFormSheetScope.isSheet(context),
          primary: OpsFormSheetScope.isSheet(context) ? false : null,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            OpsComposer(
              children: [
                OpsComposerTitle(
                  controller: _titleController,
                  hint: 'Task title',
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Title is required';
                    }
                    return null;
                  },
                ),
                Consumer(
                  builder: (context, ref, _) {
                    final companies = ref.watch(companiesProvider).companies;
                    final users = ref.watch(usersProvider).users;
                    final companyName = companies
                        .where((c) => c.id == _selectedCompanyId)
                        .firstOrNull
                        ?.name;
                    final assignee = users
                        .where((u) => u.id == _selectedAssignToUserId)
                        .firstOrNull;
                    return OpsCapsuleWrap(
                      children: [
                        OpsCapsule(
                          icon: Icons.apartment_rounded,
                          label: 'Company',
                          value: companyName ?? 'Choose',
                          filled: companyName != null,
                          onTap: _pickCompany,
                        ),
                        OpsCapsule(
                          icon: Icons.event_rounded,
                          label: 'Due',
                          value: _selectedDueDate == null
                              ? 'Choose'
                              : _formatDateTime(_selectedDueDate!),
                          filled: _selectedDueDate != null,
                          onTap: _selectDueDate,
                        ),
                        OpsCapsule(
                          icon: Icons.person_outline_rounded,
                          label: 'Assign',
                          value: assignee?.name ?? 'Anyone',
                          filled: assignee != null,
                          onTap: _pickAssignee,
                        ),
                        OpsMenuCapsule<_TaskReminder>(
                          icon: Icons.notifications_none_rounded,
                          label: 'Remind',
                          value: _reminder,
                          filled: _reminder != _TaskReminder.off,
                          onChanged: (v) => setState(() => _reminder = v),
                          options: const [
                            OpsMenuOption(value: _TaskReminder.off, label: 'Off'),
                            OpsMenuOption(value: _TaskReminder.min15, label: '15 min'),
                            OpsMenuOption(value: _TaskReminder.hour1, label: '1 hour'),
                            OpsMenuOption(value: _TaskReminder.day1, label: '1 day'),
                          ],
                        ),
                        OpsMenuCapsule<_TaskRepeat>(
                          icon: Icons.repeat_rounded,
                          label: 'Repeat',
                          value: _repeat,
                          filled: _repeat != _TaskRepeat.none,
                          onChanged: (v) => setState(() => _repeat = v),
                          options: const [
                            OpsMenuOption(value: _TaskRepeat.none, label: 'None'),
                            OpsMenuOption(value: _TaskRepeat.daily, label: 'Daily'),
                            OpsMenuOption(value: _TaskRepeat.weekly, label: 'Weekly'),
                            OpsMenuOption(value: _TaskRepeat.monthly, label: 'Monthly'),
                          ],
                        ),
                      ],
                    );
                  },
                ),
                OpsComposerNote(
                  controller: _noteController,
                  hint: 'Add a note',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _FactLine extends StatelessWidget {
  const _FactLine({
    required this.icon,
    required this.label,
    required this.value,
    this.valueColor,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final muted = ModuleCardFace.subtitle(dark);
    final ink = valueColor ??
        (value == 'None'
            ? (dark ? AppColors.darkTextTertiary : const Color(0xFFB0A8C4))
            : ModuleCardFace.title(dark));
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Icon(icon, size: 16, color: muted),
          const SizedBox(width: 10),
          SizedBox(
            width: 84,
            child: Text(
              label,
              style: TextStyle(color: muted, fontSize: 13),
            ),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(
                color: ink,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
