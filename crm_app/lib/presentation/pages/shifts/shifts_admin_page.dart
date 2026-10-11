import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../../core/utils/async_load_helper.dart';
import '../../../data/models/shift_model.dart';
import '../../../data/models/user_model.dart';
import '../../providers/user_provider.dart';
import '../../../core/constants/rbac_page_keys.dart';
import '../../../core/theme/app_page_transitions.dart';
import '../../providers/auth_provider.dart';
import '../../providers/rbac_provider.dart' show rbacMeProvider;
import '../../providers/shift_provider.dart';
import '../../widgets/list_page_state.dart';
import '../../widgets/ops/ops.dart';
import '../../widgets/loading_widget.dart';
import 'shift_form_page.dart';

/// Admin: list shifts, create, edit, delete, assign user to shift.
class ShiftsAdminPage extends ConsumerStatefulWidget {
  const ShiftsAdminPage({super.key});

  @override
  ConsumerState<ShiftsAdminPage> createState() => _ShiftsAdminPageState();
}

class _ShiftsAdminPageState extends ConsumerState<ShiftsAdminPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(shiftProvider.notifier).loadShifts();
      ref.read(usersProvider.notifier).loadUsers();
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  String _peopleCount(int n) => n == 1 ? '1 person' : '$n people';

  Future<void> _openAssign({WorkShift? shift, User? preset}) async {
    await ref.read(usersProvider.notifier).loadUsers();
    if (!mounted) return;
    final usersState = ref.read(usersProvider);
    final people = [...usersState.users]
      ..sort(
        (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      );
    final templates = ref.read(shiftProvider).shifts;
    var person = preset;
    var chosen = shift;
    var query = '';

    final result = await showBlurDialog<String>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSt) {
            final filtered = people.where((u) {
              final q = query.trim().toLowerCase();
              if (q.isEmpty) return true;
              return u.name.toLowerCase().contains(q);
            }).toList();
            final inset = MediaQuery.viewInsetsOf(ctx).bottom;
            return Padding(
              padding: EdgeInsets.only(bottom: inset),
              child: AlertDialog(
                title: const Text('Assign shift'),
                content: SizedBox(
                  width: double.maxFinite,
                  height: 380,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (shift != null)
                        Text('Shift: ${shift.name}')
                      else if (templates.isEmpty)
                        const Text('No shift templates yet.')
                      else
                        DropdownButton<String>(
                          isExpanded: true,
                          value: chosen?.id.isNotEmpty == true
                              ? chosen!.id
                              : null,
                          hint: const Text('Choose a shift'),
                          items: [
                            for (final template in templates)
                              if (template.id.isNotEmpty)
                                DropdownMenuItem(
                                  value: template.id,
                                  child: Text(template.name),
                                ),
                          ],
                          onChanged: (id) {
                            WorkShift? next;
                            for (final template in templates) {
                              if (template.id == id) {
                                next = template;
                                break;
                              }
                            }
                            setSt(() => chosen = next);
                          },
                        ),
                      const SizedBox(height: 12),
                      TextField(
                        decoration: const InputDecoration(
                          labelText: 'Search by name',
                          prefixIcon: Icon(Icons.search),
                          border: OutlineInputBorder(),
                        ),
                        onChanged: (value) => setSt(() => query = value),
                      ),
                      const SizedBox(height: 8),
                      Expanded(
                        child: people.isEmpty
                            ? Text(
                                usersState.error ?? 'No people found.',
                                style: TextStyle(
                                  color: AppThemeColors.textSecondaryColor(
                                    ctx,
                                  ),
                                ),
                              )
                            : ListView.builder(
                                itemCount: filtered.length,
                                itemBuilder: (context, index) {
                                  final user = filtered[index];
                                  final selected = person?.id == user.id;
                                  return ListTile(
                                    selected: selected,
                                    title: Text(
                                      user.name.isEmpty
                                          ? user.email
                                          : user.name,
                                    ),
                                    subtitle: Text(user.email),
                                    trailing: selected
                                        ? const Icon(Icons.check)
                                        : null,
                                    onTap: () => setSt(() => person = user),
                                  );
                                },
                              ),
                      ),
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Cancel'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(ctx, 'unassign'),
                    child: const Text('Unassign'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(ctx, 'assign'),
                    child: const Text('Assign'),
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    if (result != 'assign' && result != 'unassign') return;
    final selected = person;
    if (selected == null || selected.id.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Choose a person')),
        );
      }
      return;
    }
    if (result == 'assign' && (chosen == null || chosen!.id.isEmpty)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Choose a shift')),
        );
      }
      return;
    }

    try {
      await ref.read(shiftProvider.notifier).assignShift(
            userId: selected.id,
            shiftId: result == 'unassign' ? null : chosen!.id,
          );
      if (mounted) {
        ref.invalidate(userShiftTimingsProvider);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Updated')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e')),
        );
      }
    }
  }

  Future<void> _confirmDelete(WorkShift shift) async {
    final ok = await showOpsConfirmDialog(
      context: context,
      title: 'Delete shift?',
      message: 'Delete "${shift.name}"? This cannot be undone.',
      confirmLabel: 'Delete',
      isDestructive: true,
    );
    if (ok != true) return;
    try {
      await ref.read(shiftProvider.notifier).deleteShift(shift.id);
      if (mounted) {
        ref.invalidate(userShiftTimingsProvider);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Shift deleted')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final jwtAdmin = ref.watch(isAdminProvider);
    final me = ref.watch(rbacMeProvider);
    final canManageShifts = jwtAdmin || (me?.hasNav(RbacPageKey.hr) ?? false);
    final state = ref.watch(shiftProvider);
    final textSecondary = AppThemeColors.textSecondaryColor(context);

    ref.listen<ShiftState>(shiftProvider, (prev, next) {
      if (next.error != null &&
          prev?.error != next.error &&
          next.shifts.isNotEmpty &&
          context.mounted) {
        showRefreshErrorSnackBar(context, next.error!);
        ref.read(shiftProvider.notifier).clearError();
      }
    });

    if (!canManageShifts) {
      return OpsModuleScaffold(
      atmosphere: ModuleKind.shifts,
        title: 'Shifts',
        body: Center(
          child: Padding(
            padding: AppThemeColors.pagePaddingAll,
            child: Text(
              'Only administrators can manage shifts.',
              textAlign: TextAlign.center,
              style: TextStyle(color: textSecondary),
            ),
          ),
        ),
      );
    }

    return OpsModuleScaffold(
      atmosphere: ModuleKind.shifts,
      title: 'Shifts',
      subtitle: 'Templates & roster',
      heroTrailing: OpsModuleScaffold.heroIconButton(
        context: context,
        icon: Icons.refresh,
        tooltip: 'Refresh',
        onPressed: () {
          ref.invalidate(userShiftTimingsProvider);
          ref.read(shiftProvider.notifier).loadShifts(refresh: true);
        },
      ),
      floatingActionButton: AnimatedBuilder(
        animation: _tabController,
        builder: (context, _) {
          if (_tabController.index != 0) return const SizedBox.shrink();
          return OpsCircularFab(
            tooltip: 'New shift',
            onPressed: () async {
              final created = await showOpsFormSheet<bool>(
                context: context,
                builder: (_) => const ShiftFormPage(),
              );
              if (created == true && mounted) {
                ref.invalidate(userShiftTimingsProvider);
                ref.read(shiftProvider.notifier).loadShifts();
              }
            },
          );
        },
      ),
      body: Column(
        children: [
          TabBar(
            controller: _tabController,
            labelColor: ModuleAtmosphere.pageInk(
              ModuleKind.shifts,
              Theme.of(context).brightness,
            ),
            unselectedLabelColor: ModuleAtmosphere.pageInk(
              ModuleKind.shifts,
              Theme.of(context).brightness,
            ).withValues(alpha: 0.58),
            indicatorColor: ModuleAtmosphere.pageInk(
              ModuleKind.shifts,
              Theme.of(context).brightness,
            ),
            dividerColor: Colors.transparent,
            tabs: const [
              Tab(text: 'Templates'),
              Tab(text: 'Team roster'),
            ],
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
          AsyncScreenView(
            isLoading: state.isLoading,
            isRefreshing: state.isRefreshing,
            hasCachedData: state.shifts.isNotEmpty,
            error: state.error,
            isEmpty: state.shifts.isEmpty,
            onRetry: () => ref.read(shiftProvider.notifier).loadShifts(),
            emptyTitle: 'No shifts yet',
            emptySubtitle: 'Tap New shift to create your first template',
            emptyIcon: Icons.schedule_outlined,
            content: RefreshIndicator(
              onRefresh: () =>
                  ref.read(shiftProvider.notifier).loadShifts(refresh: true),
              child: FadeInContent(
                child: ListView.builder(
                  padding: AppThemeColors.listPagePaddingFab,
                  physics: const AlwaysScrollableScrollPhysics(),
                  itemCount: state.shifts.length,
                  itemBuilder: (context, i) {
                    final s = state.shifts[i];
                    return OpsListCard(
                      title: s.name,
                      subtitle: [
                        '${s.startTime} – ${s.endTime}',
                        _peopleCount(s.employeeIds.length),
                        if (s.weekendDays.isNotEmpty) 'Off ${s.weekendDaysLabel}',
                      ].join(' · '),
                      leading: OpsListCard.iconChip(
                        context,
                        icon: Icons.schedule_outlined,
                        color: Theme.of(context).colorScheme.secondary,
                      ),
                      showChevron: false,
                      trailing: PopupMenuButton<String>(
                        onSelected: (v) async {
                          if (v == 'edit') {
                            final ok = await Navigator.of(context).push<bool>(
                              AppPageRoute(
                                builder: (_) => ShiftFormPage(existing: s),
                              ),
                            );
                            if (ok == true && mounted) {
                              ref.invalidate(userShiftTimingsProvider);
                              ref.read(shiftProvider.notifier).loadShifts();
                            }
                          } else if (v == 'assign') {
                            _openAssign(shift: s);
                          } else if (v == 'delete') {
                            _confirmDelete(s);
                          }
                        },
                        itemBuilder: (ctx) => [
                          const PopupMenuItem(
                            value: 'edit',
                            child: Text('Edit'),
                          ),
                          const PopupMenuItem(
                            value: 'assign',
                            child: Text('Assign…'),
                          ),
                          const PopupMenuItem(
                            value: 'delete',
                            child: Text('Delete'),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
          _TeamShiftRosterTab(
            textSecondary: textSecondary,
            onPersonTap: (row) => _openAssign(
              shift: row.shift,
              preset: row.user,
            ),
          ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TeamShiftRosterTab extends ConsumerWidget {
  const _TeamShiftRosterTab({
    required this.textSecondary,
    required this.onPersonTap,
  });

  final Color textSecondary;
  final void Function(UserShiftTiming row) onPersonTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(userShiftTimingsProvider);
    final cached = async.valueOrNull ?? const <UserShiftTiming>[];
    final isLoading = async.isLoading && cached.isEmpty;
    final isRefreshing = async.isLoading && cached.isNotEmpty;
    final error = async.hasError ? async.error.toString() : null;

    return AsyncScreenView(
      isLoading: isLoading,
      isRefreshing: isRefreshing,
      hasCachedData: cached.isNotEmpty,
      error: error,
      isEmpty: cached.isEmpty,
      onRetry: () => ref.invalidate(userShiftTimingsProvider),
      emptyTitle: 'No team members',
      emptySubtitle: 'No users returned from the server',
      emptyIcon: Icons.people_outline,
      content: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(userShiftTimingsProvider);
          await ref.read(userShiftTimingsProvider.future);
        },
        child: FadeInContent(
          child: ListView.separated(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: AppThemeColors.listPagePadding.copyWith(bottom: 88),
            itemCount: cached.length + 1,
            separatorBuilder: (context, index) => const SizedBox(height: 2),
            itemBuilder: (context, i) {
              if (i == 0) {
                return Padding(
                  padding: AppThemeColors.cardListItemMargin,
                  child: Text(
                    'Each row shows times from the user shift id on their profile, or from a shift template that lists them.',
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.35,
                      color: textSecondary,
                    ),
                  ),
                );
              }
              final row = cached[i - 1];
              final u = row.user;
              return OpsListCard(
                title: u.name,
                subtitle: row.timingLine,
                leading: OpsListCard.iconChip(
                  context,
                  icon: Icons.person_outline,
                ),
                onTap: () => onPersonTap(row),
                trailing: u.isActive == false
                    ? Text(
                        'Inactive',
                        style: TextStyle(
                          fontSize: 11,
                          color: textSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      )
                    : null,
              );
            },
          ),
        ),
      ),
    );
  }
}
