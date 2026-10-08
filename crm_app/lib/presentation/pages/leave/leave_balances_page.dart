import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../widgets/ops/ops.dart';
import '../../widgets/searchable_dropdown.dart';
import '../../../data/models/leave_model.dart';
import '../../../data/models/user_model.dart';
import '../../../data/repositories/leave_repository.dart';
import '../../providers/auth_provider.dart';
import '../../providers/rbac_provider.dart' show leaveManagementElevatedProvider;
import '../../providers/leave_provider.dart';
import '../../providers/user_provider.dart';

class LeaveBalancesPage extends ConsumerStatefulWidget {
  const LeaveBalancesPage({super.key});

  @override
  ConsumerState<LeaveBalancesPage> createState() => _LeaveBalancesPageState();
}

class _LeaveBalancesPageState extends ConsumerState<LeaveBalancesPage> {
  late final TextEditingController _userIdController;
  final Map<String, TextEditingController> _balanceControllers = {};
  LeaveBalancesResult? _result;
  User? _selectedUser;
  String? _loadedUserId;
  bool _loading = false;
  String? _error;
  bool _saving = false;
  bool _appliedCurrentUser = false;

  @override
  void initState() {
    super.initState();
    final uid = ref.read(currentUserIdProvider) ?? '';
    _userIdController = TextEditingController(text: uid);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(leaveProvider.notifier).loadReportingInfo();
      ref.read(usersProvider.notifier).loadUsers();
    });
  }

  @override
  void dispose() {
    _userIdController.dispose();
    for (final c in _balanceControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _disposeBalanceControllers() {
    for (final c in _balanceControllers.values) {
      c.dispose();
    }
    _balanceControllers.clear();
  }

  bool get _canEditBalances {
    final leaveElevated = ref.read(leaveManagementElevatedProvider);
    final isMgr =
        ref.read(leaveProvider.select((s) => s.reportingInfo?.isReportingManager ?? false));
    return leaveElevated || isMgr;
  }

  User? _matchUser(List<User> users, String id) {
    for (final user in users) {
      if (user.id == id) return user;
    }
    return null;
  }

  Future<void> _load() async {
    final directory = ref.read(usersProvider).users;
    final userId = directory.isNotEmpty
        ? (_selectedUser?.id ?? '')
        : _userIdController.text.trim();
    if (userId.isEmpty) {
      setState(() {
        _error = directory.isNotEmpty ? 'Choose a person' : 'Enter an employee user ID';
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
      _result = null;
      _loadedUserId = null;
    });
    _disposeBalanceControllers();
    try {
      final repo = ref.read(leaveRepositoryProvider);
      final r = await repo.getLeaveBalances(userId);
      if (!mounted) return;
      for (final row in r.balances) {
        _balanceControllers[row.leaveTypeId] = TextEditingController(
          text: _formatBalance(row.balance),
        );
      }
      setState(() {
        _result = r;
        _loadedUserId = userId;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  String _formatBalance(double v) {
    if (v == v.roundToDouble()) return v.round().toString();
    return v.toString();
  }

  Future<void> _save() async {
    final userId = _loadedUserId ??
        (_selectedUser?.id ?? _userIdController.text.trim());
    if (userId.isEmpty || _result == null) return;
    final balances = <Map<String, dynamic>>[];
    for (final row in _result!.balances) {
      final c = _balanceControllers[row.leaveTypeId];
      if (c == null) continue;
      final parsed = double.tryParse(c.text.trim());
      if (parsed == null || parsed < 0) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Invalid balance for ${row.leaveTypeName ?? row.leaveTypeId}'),
          ),
        );
        return;
      }
      balances.add({
        'leaveTypeId': row.leaveTypeId,
        'balance': parsed,
      });
    }
    if (balances.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No balances to save')),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      await ref.read(leaveRepositoryProvider).setLeaveBalances(userId, balances);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Balances updated')),
      );
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textPrimary = AppThemeColors.textPrimaryColor(context);
    final textSecondary = AppThemeColors.textSecondaryColor(context);
    final borderColor = AppThemeColors.borderColor(context);
    final cardFill = AppThemeColors.cardColor(context);
    final surfaceColor = AppThemeColors.surfaceColor(context);
    final canEdit = _canEditBalances;
    final usersState = ref.watch(usersProvider);
    final directory = usersState.users;

    if (!_appliedCurrentUser && directory.isNotEmpty && _selectedUser == null) {
      _appliedCurrentUser = true;
      final match = _matchUser(directory, ref.read(currentUserIdProvider) ?? '');
      if (match != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _selectedUser == null) {
            setState(() => _selectedUser = match);
          }
        });
      }
    }

    final loadedName = _selectedUser?.name.trim();
    final showLoadedName = _result != null &&
        loadedName != null &&
        loadedName.isNotEmpty;

    return OpsModuleScaffold(
      atmosphere: ModuleKind.leave,
      title: 'Leave balances',
      subtitle: 'Allocations by type',
      body: ListView(
        padding: AppThemeColors.pagePaddingAll,
        children: [
          Text(
            'View or update allocated days per leave type. Access follows the API (self, admin, or reporting manager).',
            style: TextStyle(color: textSecondary, fontSize: 14, height: 1.35),
          ),
          const SizedBox(height: 16),
          if (directory.isNotEmpty)
            SearchableDropdown<User>(
              items: directory,
              value: _selectedUser,
              hintText: 'Search by name',
              labelText: 'Person',
              dropdownColor: surfaceColor,
              textColor: textPrimary,
              hintColor: textSecondary,
              isLoading: usersState.isLoading,
              itemLabelBuilder: (user) =>
                  user.name.isEmpty ? user.email : '${user.name} (${user.email})',
              onChanged: (user) {
                setState(() {
                  _selectedUser = user;
                  _result = null;
                  _loadedUserId = null;
                  _error = null;
                });
                _disposeBalanceControllers();
              },
            )
          else if (usersState.isLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: LinearProgressIndicator(),
            )
          else
            TextField(
            scrollPadding: EdgeInsets.only(
              bottom: MediaQuery.viewInsetsOf(context).bottom + 180,
            ),
            onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
              controller: _userIdController,
              decoration: const InputDecoration(
                labelText: 'Employee user ID',
                border: OutlineInputBorder(),
                helperText: 'People list unavailable. Enter the employee user id.',
              ),
              style: TextStyle(color: textPrimary),
            ),
          const SizedBox(height: 12),
          Row(
            children: [
              FilledButton(
                onPressed: _loading ? null : _load,
                child: _loading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Load'),
              ),
              if (canEdit && _result != null && _result!.balances.isNotEmpty) ...[
                const SizedBox(width: 12),
                FilledButton.tonal(
                  onPressed: _saving ? null : _save,
                  child: _saving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Save balances'),
                ),
              ],
            ],
          ),
          if (_error != null) ...[
            const SizedBox(height: 16),
            Text(
              _error!,
              style: TextStyle(
                color: Theme.of(context).colorScheme.error,
              ),
            ),
          ],
          if (_result != null && showLoadedName) ...[
            const SizedBox(height: 20),
            Text(
              loadedName,
              style: TextStyle(
                color: textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          if (_result != null && !showLoadedName && _loadedUserId != null) ...[
            const SizedBox(height: 20),
            Text(
              'Selected user',
              style: TextStyle(
                color: textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _loadedUserId!,
              style: TextStyle(
                color: textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          if (_result != null && _result!.balances.isEmpty) ...[
            const SizedBox(height: 24),
            Text(
              'No balance rows returned.',
              style: TextStyle(color: textSecondary),
            ),
          ],
          if (_result != null && _result!.balances.isNotEmpty) ...[
            const SizedBox(height: 12),
            ..._result!.balances.map((row) {
              final inactive = row.isActive == false;
              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: cardFill,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: borderColor),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        row.leaveTypeName ?? row.leaveTypeId,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: textPrimary,
                        ),
                      ),
                      if (inactive)
                        Text(
                          'Inactive type',
                          style: TextStyle(fontSize: 12, color: textSecondary),
                        ),
                      const SizedBox(height: 8),
                      if (canEdit)
                        TextField(
            scrollPadding: EdgeInsets.only(
              bottom: MediaQuery.viewInsetsOf(context).bottom + 180,
            ),
            onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
                          controller: _balanceControllers[row.leaveTypeId],
                          decoration: const InputDecoration(
                            labelText: 'Days',
                            border: OutlineInputBorder(),
                          ),
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                          ],
                          style: TextStyle(color: textPrimary),
                        )
                      else
                        Text(
                          'Days: ${_formatBalance(row.balance)}',
                          style: TextStyle(color: textSecondary),
                        ),
                    ],
                  ),
                ),
              );
            }),
          ],
        ],
      ),
    );
  }
}
