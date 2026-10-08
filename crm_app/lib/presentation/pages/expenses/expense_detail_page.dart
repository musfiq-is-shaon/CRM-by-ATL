import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/constants/rbac_page_keys.dart';
import '../../../core/theme/app_page_transitions.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/expense_model.dart';
import '../../providers/expense_provider.dart';
import '../../providers/rbac_provider.dart';
import '../../widgets/crm_card.dart';
import '../../widgets/ops/ops.dart';
import '../../widgets/status_badge.dart';
import 'expense_form_page.dart';

class ExpenseDetailPage extends ConsumerWidget {
  final String expenseId;

  const ExpenseDetailPage({super.key, required this.expenseId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAdmin = ref.watch(rbacModuleAdminProvider(RbacPageKey.expenses));
    final expenseAsync = ref.watch(expenseDetailProvider(expenseId));
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = ModuleCardFace.title(dark);
    final muted = ModuleCardFace.subtitle(dark);
    final mark = ModuleCardFace.mark(ModuleKind.expenses, dark);

    return ModuleScope(
      kind: ModuleKind.expenses,
      child: DefaultTextStyle(
        style: uiTextStyle(color: ink, fontSize: 13),
        child: expenseAsync.when(
        loading: () => const Padding(
          padding: EdgeInsets.symmetric(vertical: 36),
          child: Center(
            child: SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
        ),
        error: (error, _) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Could not load this conveyance',
                      style: uiTextStyle(
                        color: ink,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: Icon(Icons.close_rounded, color: ink),
                  ),
                ],
              ),
              Text(
                error.toString(),
                style: uiTextStyle(
                  color: muted,
                  fontSize: 13,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => ref.refresh(expenseDetailProvider(expenseId)),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
        data: (expense) => _DetailBody(
          expense: expense,
          ink: ink,
          muted: muted,
          mark: mark,
          isAdmin: isAdmin,
          onEdit: () {
            Navigator.push(
              context,
              AppPageRoute(
                builder: (_) => ExpenseFormPage(expenseId: expenseId),
              ),
            );
          },
          onDelete: () => _showDeleteDialog(context, ref),
        ),
      ),
      ),
    );
  }

  Future<void> _showDeleteDialog(BuildContext context, WidgetRef ref) async {
    final confirmed = await showOpsConfirmDialog(
      context: context,
      title: 'Delete conveyance',
      message:
          'Are you sure you want to delete this conveyance? This action cannot be undone.',
      confirmLabel: 'Delete',
      isDestructive: true,
    );
    if (confirmed != true) return;
    await ref.read(expensesProvider.notifier).deleteExpense(expenseId);
    if (context.mounted) {
      Navigator.pop(context);
    }
  }
}

class _DetailBody extends StatelessWidget {
  const _DetailBody({
    required this.expense,
    required this.ink,
    required this.muted,
    required this.mark,
    required this.isAdmin,
    required this.onEdit,
    required this.onDelete,
  });

  final Expense expense;
  final Color ink;
  final Color muted;
  final Color mark;
  final bool isAdmin;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final company = expense.company?.name.trim() ?? '';
    final purposeName = expense.purposeName?.trim() ?? '';
    final notes = expense.purpose?.trim() ?? '';
    final purpose = purposeName.isNotEmpty
        ? purposeName
        : (notes.isNotEmpty ? notes : 'Not set');
    final showNotes =
        purposeName.isNotEmpty && notes.isNotEmpty && notes != purposeName;
    final who = expense.createdByUser?.name.trim();
    final when = expense.date;
    final dateLabel = when == null
        ? 'Not set'
        : '${when.day}/${when.month}/${when.year}';

    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 12, 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'Close',
                onPressed: () => Navigator.of(context).maybePop(),
                icon: Icon(Icons.close_rounded, color: ink),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: mark,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            company.isEmpty ? 'Conveyance' : company,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: uiTextStyle(
                              color: ink,
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.only(left: 16),
                      child: Text(
                        expense.formattedAmount,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: uiTextStyle(color: muted, fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              StatusBadge(
                status: expense.status,
                type: 'expense',
                compact: true,
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 2, 4, 10),
            child: Text(
              _routeLine(expense.fromLocation, expense.toLocation),
              style: uiTextStyle(
                color: ink,
                fontSize: 14,
                fontWeight: FontWeight.w500,
                height: 1.25,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 16, right: 4),
            child: OpsCapsuleWrap(
              children: [
                OpsCapsule(
                  icon: Icons.apartment_rounded,
                  label: 'Company',
                  value: company.isEmpty ? 'Not set' : company,
                  filled: company.isNotEmpty,
                ),
                OpsCapsule(
                  icon: Icons.event_rounded,
                  label: 'Date',
                  value: dateLabel,
                  filled: when != null,
                ),
                OpsCapsule(
                  icon: Icons.alt_route_rounded,
                  label: 'Trip',
                  value: _tripTypeLabel(expense.tripType),
                  filled: expense.tripType != null,
                ),
                OpsCapsule(
                  icon: Icons.flag_outlined,
                  label: 'Purpose',
                  value: purpose,
                  filled: purpose != 'Not set',
                ),
                OpsCapsule(
                  icon: Icons.person_outline,
                  label: 'By',
                  value: (who != null && who.isNotEmpty) ? who : 'Unknown',
                  filled: who != null && who.isNotEmpty,
                ),
                if (expense.tripType == 'round_trip' &&
                    expense.amountReturn != null)
                  OpsCapsule(
                    icon: Icons.payments_outlined,
                    label: 'Return',
                    value:
                        '${AppConstants.currencySymbol}${expense.amountReturn!.toStringAsFixed(2)}',
                    filled: true,
                  ),
              ],
            ),
          ),
          if (showNotes)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 4, 0),
              child: Text(
                notes,
                style: uiTextStyle(
                  color: muted,
                  fontSize: 13,
                  height: 1.35,
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(left: 8, top: 4),
            child: Row(
              children: [
                if (isAdmin)
                  TextButton(
                    onPressed: onEdit,
                    child: const Text('Edit'),
                  ),
                TextButton(
                  onPressed: onDelete,
                  style: TextButton.styleFrom(
                    foregroundColor: Theme.of(context).colorScheme.error,
                  ),
                  child: const Text('Delete'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _routeLine(String? from, String? to) {
    final start = from?.trim() ?? '';
    final end = to?.trim() ?? '';
    if (start.isEmpty && end.isEmpty) return 'Route not set';
    return '${start.isEmpty ? '—' : start} → ${end.isEmpty ? '—' : end}';
  }

  String _tripTypeLabel(String? tripType) {
    switch (tripType) {
      case 'single_trip':
        return 'Single';
      case 'round_trip':
        return 'Round';
      default:
        return 'Not set';
    }
  }
}
