import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/rbac_page_keys.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../../core/theme/design_tokens.dart';
import '../../../core/theme/app_page_transitions.dart';
import '../../providers/sale_provider.dart';
import '../../providers/task_provider.dart';
import '../../providers/contact_provider.dart';
import '../../providers/theme_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/rbac_prefetch.dart';
import '../../providers/rbac_provider.dart'
    show
        RbacLoadStatus,
        rbacProvider,
        rbacMeProvider,
        rbacAccessDigestProvider,
        rbacModuleAdminProvider,
        dashboardQuickActionSalesProvider,
        dashboardQuickActionExpensesProvider,
        dashboardTasksModuleProvider;
import '../../widgets/loading_widget.dart';
import '../../widgets/error_widget.dart' as app_widgets;
import '../../widgets/status_badge.dart';
import '../../widgets/crm_card.dart';
import '../../widgets/matte_glass.dart';
import '../../widgets/ops/ops.dart';
import '../../widgets/app_motion.dart';
import '../sales/sale_detail_page.dart';
import '../tasks/task_detail_page.dart';
import '../tasks/tasks_list_page.dart';
import '../expenses/expense_form_page.dart';
import '../attendance/widgets/today_attendance_card.dart';
import '../../providers/attendance_provider.dart';
import '../../providers/notifications_provider.dart';
import '../main/notifications_page.dart';
import '../../../data/models/task_model.dart';

class DashboardPage extends ConsumerStatefulWidget {
  const DashboardPage({super.key});

  @override
  ConsumerState<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends ConsumerState<DashboardPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      prefetchCrmLookupData(ref, ref.read(rbacMeProvider));
      ref.read(notificationsProvider.notifier).load(silent: true);
    });
  }

  Future<void> _refreshData() async {
    await ref.read(rbacProvider.notifier).load();
    final me = ref.read(rbacMeProvider);
    final futures = <Future<void>>[
      ref.read(notificationsProvider.notifier).load(silent: true),
    ];
    if (me != null) {
      futures.add(prefetchCrmLookupData(ref, me));
      if (me.hasModuleAccess(RbacPageKey.sales)) {
        futures.add(ref.read(salesProvider.notifier).loadSales());
      }
      if (me.hasModuleAccess(RbacPageKey.tasks)) {
        futures.add(ref.read(tasksProvider.notifier).loadTasks());
      }
      if (me.canNavContacts) {
        futures.add(ref.read(contactsProvider.notifier).loadContacts());
      }
      if (me.hasNav(RbacPageKey.attendance) || me.hasNav(RbacPageKey.hr)) {
        futures.add(ref.read(attendanceProvider.notifier).loadToday());
      }
    }
    await Future.wait(futures);
  }

  @override
  Widget build(BuildContext context) {
    final tasksState = ref.watch(tasksProvider);
    final themeMode = ref.watch(themeProvider);
    final isDarkMode = themeMode == ThemeMode.dark;
    final authState = ref.watch(authProvider);
    final notificationsState = ref.watch(notificationsProvider);
    final me = ref.watch(rbacMeProvider);
    ref.watch(rbacAccessDigestProvider);
    final tasksModuleAdmin = ref.watch(
      rbacModuleAdminProvider(RbacPageKey.tasks),
    );
    final canSales = ref.watch(dashboardQuickActionSalesProvider);
    final canTasks = ref.watch(dashboardTasksModuleProvider);
    final canExpenses = ref.watch(dashboardQuickActionExpensesProvider);
    final salesLead = me?.isModuleAdmin(RbacPageKey.sales) ?? false;
    final canAttendance =
        me != null &&
        (me.hasNav(RbacPageKey.attendance) || me.hasNav(RbacPageKey.hr));
    final userFilteredTasks = ref.watch(userFilteredTasksProvider);
    final greeting = _greetingForTimeOfDay();

    final onHero = Theme.of(context).brightness == Brightness.dark
        ? AppColors.darkTextPrimary
        : AppColors.textPrimary;

    final unread = notificationsState.unreadCount;

    final rbacStatus = ref.watch(rbacProvider.select((s) => s.status));
    final permissionsBootstrapping =
        authState.status == AuthStatus.loading ||
        authState.status == AuthStatus.initial ||
        (authState.status == AuthStatus.authenticated &&
            me == null &&
            (rbacStatus == RbacLoadStatus.idle ||
                rbacStatus == RbacLoadStatus.loading));
    if (permissionsBootstrapping) {
      return Scaffold(
        backgroundColor: MatteBackdrop.base(context),
        body: const SafeArea(child: DashboardSkeleton()),
      );
    }

    return ModuleScope(
      kind: ModuleKind.dashboard,
      child: Scaffold(
      backgroundColor: MatteBackdrop.base(context),
      body: MatteBackdrop(
        child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.xl,
                AppSpacing.sm,
                AppSpacing.lg,
                0,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 6),
                            Text(
                              greeting.toUpperCase(),
                              style: TextStyle(
                                color: onHero.withValues(alpha: 0.62),
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 1.8,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              (authState.user?.name.trim().isNotEmpty ?? false)
                                  ? 'Hi, ${authState.user!.name.trim()}!'
                                  : 'Hi!',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: onHero,
                                fontSize: 34,
                                fontWeight: FontWeight.w600,
                                letterSpacing: -1.2,
                                height: 1.05,
                              ),
                            ),
                          ],
                        ),
                      ),
                      _DashboardIconButton(
                        icon: Icons.notifications_outlined,
                        badge: unread > 0,
                        lightOnColor: false,
                        onPressed: () {
                          Navigator.push(
                            context,
                            AppPageRoute(
                              builder: (context) => const NotificationsPage(),
                            ),
                          );
                        },
                      ),
                      const SizedBox(width: 6),
                      _DashboardIconButton(
                        icon: isDarkMode
                            ? Icons.light_mode_outlined
                            : Icons.dark_mode_outlined,
                        lightOnColor: false,
                        onPressed: () {
                          ref.read(themeProvider.notifier).toggleTheme();
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: ScrollEdgeBlur(
              child: RefreshIndicator(
                onRefresh: _refreshData,
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    if (canAttendance)
                      const SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            AppSpacing.xl,
                            28,
                            AppSpacing.xl,
                            0,
                          ),
                          child: TodayAttendanceCardWidget(),
                        ),
                      ),
                    SliverToBoxAdapter(
                      child: FadeSlideIn(
                        child: _DashboardQuickActions(
                          canTasks: canTasks,
                          canSales: canSales,
                          salesLead: salesLead,
                          canConveyance: canExpenses,
                        ),
                      ),
                    ),
                    if (tasksModuleAdmin && canTasks) ...[
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.xl,
                            22,
                            AppSpacing.xl,
                            8,
                          ),
                          child: _DashLabel(
                            title: 'Recent tasks',
                            trailing: GestureDetector(
                              onTap: () {
                                Navigator.push(
                                  context,
                                  AppPageRoute(
                                    builder: (context) =>
                                        const TasksListPage(),
                                  ),
                                );
                              },
                              child: Text(
                                'View All',
                                style: TextStyle(
                                  color: DashboardCardTone.title(
                                    Theme.of(context).brightness ==
                                        Brightness.dark,
                                  ),
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (tasksState.isLoading && userFilteredTasks.isEmpty)
                        const SliverToBoxAdapter(
                          child: SizedBox(
                            height: 104,
                            child: OpsListSkeleton(itemCount: 3),
                          ),
                        )
                      else if (userFilteredTasks.isEmpty)
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: AppThemeColors.pagePaddingAll,
                            child: app_widgets.EmptyStateWidget(
                              title: 'No tasks yet',
                              subtitle:
                                  'Create your first task to get started',
                              icon: Icons.task_alt,
                            ),
                          ),
                        )
                      else
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(
                              AppSpacing.xl,
                              4,
                              AppSpacing.xl,
                              0,
                            ),
                            child: _RecentTaskStack(
                              tasks: userFilteredTasks.take(4).toList(),
                            ),
                          ),
                        ),
                    ],
                    const SliverToBoxAdapter(child: SizedBox(height: 120)),
                  ],
                ),
              ),
            ),
          ),
        ],
        ),
      ),
    ),
    );
  }
}

String _greetingForTimeOfDay() {
  final hour = DateTime.now().hour;
  if (hour < 12) return 'Good morning';
  if (hour < 17) return 'Good afternoon';
  return 'Good evening';
}

class _RecentTaskStack extends StatefulWidget {
  const _RecentTaskStack({required this.tasks});

  final List<Task> tasks;

  @override
  State<_RecentTaskStack> createState() => _RecentTaskStackState();
}

class _RecentTaskStackState extends State<_RecentTaskStack>
    with SingleTickerProviderStateMixin {
  int _index = 0;
  double _drag = 0;
  late final AnimationController _fly;
  VoidCallback? _tick;

  @override
  void initState() {
    super.initState();
    _fly = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 180),
    );
  }

  @override
  void dispose() {
    _fly.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant _RecentTaskStack oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_index >= widget.tasks.length) _index = 0;
  }

  void _open(Task task) {
    Navigator.push(
      context,
      AppPageRoute(builder: (_) => TaskDetailPage(taskId: task.id)),
    );
  }

  void _glide(double target, {VoidCallback? onDone}) {
    if (_tick != null) _fly.removeListener(_tick!);
    final start = _drag;
    _tick = () {
      if (!mounted) return;
      setState(() {
        _drag = start + (target - start) * Curves.easeOut.transform(_fly.value);
      });
    };
    _fly.addListener(_tick!);
    _fly.forward(from: 0).whenComplete(() {
      if (_tick != null) _fly.removeListener(_tick!);
      _tick = null;
      onDone?.call();
    });
  }

  void _endDrag(DragEndDetails details) {
    final width = MediaQuery.sizeOf(context).width;
    final velocity = details.primaryVelocity ?? 0;
    final thrown = _drag.abs() > width * 0.22 || velocity.abs() > 650;
    if (!thrown || widget.tasks.length < 2) {
      _glide(0);
      return;
    }
    final forward = _drag < 0 || (_drag == 0 && velocity < 0);
    _glide(forward ? -width : width, onDone: () {
      if (!mounted) return;
      setState(() {
        _index = forward
            ? (_index + 1) % widget.tasks.length
            : (_index - 1 + widget.tasks.length) % widget.tasks.length;
        _drag = 0;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final tasks = widget.tasks;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final depthCount = tasks.length < 3 ? tasks.length : 3;
    return Column(
      children: [
        SizedBox(
          height: 104,
          child: Stack(
            alignment: Alignment.bottomCenter,
            clipBehavior: Clip.none,
            children: [
              for (var depth = depthCount - 1; depth >= 0; depth--)
                _layer(tasks[(_index + depth) % tasks.length], depth),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          '${_index + 1} of ${tasks.length}',
          style: TextStyle(
            color: ModuleCardFace.subtitle(dark),
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        if (tasks.length > 1) ...[
          const SizedBox(height: 2),
          Text(
            'Swipe to see the next',
            style: TextStyle(
              color: ModuleCardFace.subtitle(dark),
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ],
    );
  }

  Widget _layer(Task task, int depth) {
    final front = depth == 0;
    final width = MediaQuery.sizeOf(context).width;
    final leave = (_drag.abs() / width).clamp(0.0, 1.0);
    final opacity = front ? (1 - leave) : 1.0;
    final card = Opacity(
      opacity: opacity,
      child: Transform.translate(
        offset: Offset(front ? _drag : 0, -8.0 * depth),
        child: Transform.scale(
          scale: 1 - depth * 0.04,
          alignment: Alignment.bottomCenter,
          child: Transform.rotate(
            angle: front ? _drag / 900 : 0,
            child: _TaskStackCard(task: task),
          ),
        ),
      ),
    );
    if (!front) return IgnorePointer(child: card);
    return GestureDetector(
      onHorizontalDragUpdate: (details) {
        setState(() => _drag += details.delta.dx);
      },
      onHorizontalDragEnd: _endDrag,
      onTap: () => _open(task),
      child: card,
    );
  }
}

class _TaskStackCard extends StatelessWidget {
  const _TaskStackCard({required this.task});

  final Task task;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final title = TaskCardInk.title(dark);
    final subtitle = TaskCardInk.meta(dark);
    final pending = task.status == 'pending';
    final finished =
        task.status == 'completed' || task.status == 'cancelled';
    final titleInk = pending
        ? StatusInk.foreground(dark, StatusTone.bad)
        : title;
    final company = task.company?.name.trim() ?? '';
    final assignee = task.assignToUser?.name.trim() ?? '';
    final due = task.dueDatetime;
    final when = due == null
        ? ''
        : (task.remainingLabel == null
            ? 'Due ${_shortDue(due)}'
            : '${task.remainingLabel} · ${_shortDue(due)}');

    return CRMCard(
      backgroundColor: ModuleCardFace.face(ModuleKind.dashboard, dark),
      padding: const EdgeInsets.fromLTRB(14, 8, 12, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  task.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: titleInk,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    height: 1.1,
                    decoration:
                        finished ? TextDecoration.lineThrough : null,
                    decorationColor: titleInk,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              StatusBadge(status: task.status, type: 'task', compact: true),
            ],
          ),
          if (company.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              company,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: TaskCardInk.body(dark),
                fontSize: 12,
                fontWeight: FontWeight.w600,
                height: 1.2,
              ),
            ),
          ],
          if (when.isNotEmpty || assignee.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              [
                if (when.isNotEmpty) when,
                if (assignee.isNotEmpty) assignee,
              ].join(' · '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: task.isOverdue
                    ? StatusInk.foreground(dark, StatusTone.bad)
                    : subtitle,
                fontSize: 12,
                height: 1.2,
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _shortDue(DateTime due) {
    final local = due.toLocal();
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '${local.day}/${local.month} $hour:$minute';
  }
}

class _DashboardQuickActions extends StatelessWidget {
  const _DashboardQuickActions({
    required this.canTasks,
    required this.canSales,
    required this.salesLead,
    required this.canConveyance,
  });

  final bool canTasks;
  final bool canSales;
  final bool salesLead;
  final bool canConveyance;

  @override
  Widget build(BuildContext context) {
    final actions = <_QuickActionData>[
      if (canTasks)
        _QuickActionData(
          label: 'Tasks',
          icon: Icons.task_alt_rounded,
          onTap: () {
            Navigator.push(
              context,
              AppPageRoute(
                builder: (context) => const TasksListPage(),
              ),
            );
          },
        ),
      if (canSales)
        _QuickActionData(
          label: salesLead ? 'Add lead' : 'Add deal',
          icon: Icons.trending_up_rounded,
          onTap: () => showOpsFormSheet(
            context: context,
            builder: (_) => const SaleFormPage(),
          ),
        ),
      if (canConveyance)
        _QuickActionData(
          label: 'Add conveyance',
          icon: Icons.receipt_long_outlined,
          onTap: () => showOpsFormSheet(
            context: context,
            builder: (_) => const ExpenseFormPage(),
          ),
        ),
    ];
    if (actions.isEmpty) return const SizedBox.shrink();

    final dark = Theme.of(context).brightness == Brightness.dark;
    final cs = Theme.of(context).colorScheme;
    final accents = [cs.primary, cs.tertiary, cs.secondary];

    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.xl, 28, AppSpacing.xl, 0),
      child: Row(
        children: [
          for (var i = 0; i < actions.length; i++) ...[
            if (i > 0) const SizedBox(width: 10),
            Expanded(
              child: _QuickActionButton(
                data: actions[i],
                accent: accents[i % accents.length],
                dark: dark,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _QuickActionData {
  const _QuickActionData({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
}

class _QuickActionButton extends StatelessWidget {
  const _QuickActionButton({
    required this.data,
    required this.accent,
    required this.dark,
  });

  final _QuickActionData data;
  final Color accent;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    return CRMCard(
      onTap: data.onTap,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 16),
      child: Column(
        children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: dark ? 0.28 : 0.16),
              shape: BoxShape.circle,
            ),
            child: Icon(data.icon, color: accent, size: 22),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 16,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                data.label,
                textAlign: TextAlign.center,
                maxLines: 1,
                softWrap: false,
                style: TextStyle(
                  color: DashboardCardTone.title(dark),
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  height: 1.15,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DashLabel extends StatelessWidget {
  const _DashLabel({required this.title, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Text(
            title.toUpperCase(),
            style: TextStyle(
              color: DashboardCardTone.subtitle(dark),
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.6,
            ),
          ),
        ),
        ?trailing,
      ],
    );
  }
}

class _DashboardIconButton extends StatelessWidget {
  const _DashboardIconButton({
    required this.icon,
    required this.onPressed,
    this.badge = false,
    this.lightOnColor = false,
  });

  final IconData icon;
  final VoidCallback onPressed;
  final bool badge;
  final bool lightOnColor;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final bg = DashboardCardTone.face(dark);
    final fg = DashboardCardTone.title(dark);
    final border = dark
        ? Colors.white.withValues(alpha: 0.14)
        : const Color(0xFFD5E2F7);
    final _ = lightOnColor;
    return Container(
      decoration: BoxDecoration(
        color: bg,
        shape: BoxShape.circle,
        border: Border.all(color: border),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1A2748).withValues(alpha: dark ? 0.28 : 0.08),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          IconButton(
            onPressed: onPressed,
            icon: Icon(icon, color: fg),
            visualDensity: VisualDensity.compact,
          ),
          if (badge)
            Positioned(
              right: 8,
              top: 8,
              child: Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: cs.error,
                  shape: BoxShape.circle,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

