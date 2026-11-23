import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../../data/repositories/user_repository.dart';
import '../../../data/models/user_model.dart';
import '../../providers/shift_provider.dart';
import '../../widgets/avatar_widget.dart';
import '../../widgets/list_page_state.dart';
import '../../widgets/ops/ops.dart';

final usersProvider = FutureProvider<List<User>>((ref) async {
  final repository = ref.watch(userRepositoryProvider);
  return repository.getUsers();
});

class UsersPage extends ConsumerStatefulWidget {
  const UsersPage({super.key});

  @override
  ConsumerState<UsersPage> createState() => _UsersPageState();
}

class _UsersPageState extends ConsumerState<UsersPage> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final usersAsync = ref.watch(usersProvider);
    final query = _search.text.trim().toLowerCase();
    final shiftTimings = ref.watch(userShiftTimingsProvider);
    final shiftLines = shiftTimings.maybeWhen(
          data: (list) => {
            for (final r in list) r.user.id: r.timingLine,
          },
          orElse: () => <String, String>{},
        );

    final surfaceColor = AppThemeColors.surfaceColor(context);
    final textPrimary = AppThemeColors.textPrimaryColor(context);
    final textSecondary = AppThemeColors.textSecondaryColor(context);
    final cs = Theme.of(context).colorScheme;
    final primaryColor = cs.primary;
    final accentColor = cs.tertiary;

    return OpsModuleScaffold(
      atmosphere: ModuleKind.admin,
      title: 'Users',
      subtitle: 'Team members',
      heroTrailing: OpsModuleScaffold.heroIconButton(
        context: context,
        icon: Icons.add,
        tooltip: 'Add user',
        onPressed: () => _showCreateUserDialog(context),
      ),
      body: usersAsync.when(
        loading: () => ListPageState(
          isLoading: true,
          error: null,
          isEmpty: false,
          onRetry: () {
            ref.invalidate(usersProvider);
            ref.invalidate(userShiftTimingsProvider);
          },
          emptyTitle: '',
          emptySubtitle: '',
          emptyIcon: Icons.people_outline,
          content: const SizedBox.shrink(),
        ),
        error: (error, stack) => ListPageState(
          isLoading: false,
          error: error.toString(),
          isEmpty: false,
          onRetry: () {
            ref.invalidate(usersProvider);
            ref.invalidate(userShiftTimingsProvider);
          },
          emptyTitle: '',
          emptySubtitle: '',
          emptyIcon: Icons.people_outline,
          content: const SizedBox.shrink(),
        ),
        data: (users) {
          final visible = query.isEmpty
              ? users
              : users
                  .where((user) => user.name.toLowerCase().contains(query))
                  .toList();
          return Column(
            children: [
              if (users.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: TextField(
                    controller: _search,
                    textInputAction: TextInputAction.search,
                    decoration: const InputDecoration(
                      hintText: 'Search by name',
                      prefixIcon: Icon(Icons.search),
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              Expanded(
                child: ListPageState(
            isLoading: false,
            error: null,
            isEmpty: users.isEmpty,
            onRetry: () {
              ref.invalidate(usersProvider);
              ref.invalidate(userShiftTimingsProvider);
            },
            emptyTitle: 'No users found',
            emptySubtitle: 'Add your first user',
            emptyIcon: Icons.people_outline,
            content: visible.isEmpty
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: const [
                      SizedBox(height: 48),
                      OpsEmptyState(
                        title: 'No matching people',
                        subtitle: 'Try a different name',
                        icon: Icons.person_search_outlined,
                      ),
                    ],
                  )
                : RefreshIndicator(
              onRefresh: () async {
                ref.invalidate(usersProvider);
                ref.invalidate(userShiftTimingsProvider);
                await Future.wait([
                  ref.read(usersProvider.future),
                  ref.read(userShiftTimingsProvider.future),
                ]);
              },
              child: ListView.builder(
                padding: AppThemeColors.listPagePadding,
                itemCount: visible.length,
                itemBuilder: (context, index) {
                  final user = visible[index];
                  final shiftLabel = !shiftTimings.hasValue
                      ? 'Loading shift…'
                      : (shiftLines[user.id] ?? 'No shift assigned');
                  final role = user.role ?? 'user';
                  return OpsListCard(
                    staggerIndex: index,
                    title: user.name,
                    subtitle: '$role · $shiftLabel',
                    leading: AvatarWidget(name: user.name, size: 36),
                    onTap: () {
                      _showUserDetailsDialog(
                        context,
                        user,
                        textPrimary,
                        textSecondary,
                        surfaceColor,
                        primaryColor,
                        accentColor,
                        shiftLines[user.id],
                      );
                    },
                  );
                },
              ),
            ),
          ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showUserDetailsDialog(
    BuildContext context,
    User user,
    Color textPrimary,
    Color textSecondary,
    Color surfaceColor,
    Color primaryColor,
    Color accentColor,
    String? shiftTimingLine,
  ) {
    showBlurDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: surfaceColor,
        title: Text(user.name, style: TextStyle(color: textPrimary)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildDetailRow('Email', user.email, textPrimary, textSecondary),
            _buildDetailRow(
              'Phone',
              (user.phone ?? '').trim().isEmpty ? '—' : user.phone!.trim(),
              textPrimary,
              textSecondary,
            ),
            _buildDetailRow(
              'Role',
              user.role ?? 'user',
              textPrimary,
              textSecondary,
            ),
            _buildDetailRow(
              'Shift',
              (shiftTimingLine == null || shiftTimingLine.trim().isEmpty)
                  ? 'No shift assigned'
                  : shiftTimingLine,
              textPrimary,
              textSecondary,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Close', style: TextStyle(color: textSecondary)),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              // Navigate to edit user
            },
            child: Text('Edit', style: TextStyle(color: primaryColor)),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(
    String label,
    String value,
    Color textPrimary,
    Color textSecondary,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 60,
            child: Text(
              label,
              style: TextStyle(color: textSecondary, fontSize: 13),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showCreateUserDialog(BuildContext context) {
    final surfaceColor = AppThemeColors.surfaceColor(context);
    final textPrimary = AppThemeColors.textPrimaryColor(context);
    final textSecondary = AppThemeColors.textSecondaryColor(context);

    showBlurDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: surfaceColor,
        title: Text('Create User', style: TextStyle(color: textPrimary)),
        content: Text(
          'User creation form would go here.',
          style: TextStyle(color: textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel', style: TextStyle(color: textSecondary)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Create'),
          ),
        ],
      ),
    );
  }
}
