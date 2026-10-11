import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/rbac_page_keys.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../../core/theme/design_tokens.dart';
import '../../../data/models/company_model.dart';
import '../../../data/models/expense_model.dart';
import '../../providers/expense_provider.dart';
import '../../providers/company_provider.dart';
import '../../providers/rbac_provider.dart'
    show rbacAccessDigestProvider, rbacModuleAdminProvider;
import '../../../core/utils/async_load_helper.dart';
import '../../widgets/floating_pill_nav.dart';
import '../../widgets/crm_card.dart';
import '../../widgets/app_search_filter_bar.dart';
import '../../widgets/ops/ops.dart';
import '../../widgets/searchable_dropdown.dart';
import '../../widgets/status_badge.dart';
import '../../widgets/loading_widget.dart';
import '../../widgets/list_page_state.dart';
import 'expense_detail_page.dart';
import 'expense_form_page.dart';

class ExpensesListPage extends ConsumerStatefulWidget {
  const ExpensesListPage({super.key});

  @override
  ConsumerState<ExpensesListPage> createState() => _ExpensesListPageState();
}

class _ExpensesListPageState extends ConsumerState<ExpensesListPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(expensesProvider.notifier).loadExpenses();
      ref.read(companiesProvider.notifier).loadCompanies();
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(rbacAccessDigestProvider);
    ref.watch(rbacModuleAdminProvider(RbacPageKey.expenses));
    final expensesState = ref.watch(expensesProvider);

    ref.listen<String?>(
      expensesProvider.select((s) => s.error),
      (previous, next) {
        if (next != null &&
            next != previous &&
            expensesState.expenses.isNotEmpty) {
          showRefreshErrorSnackBar(context, next);
        }
      },
    );

    final tabInk = ModuleAtmosphere.pageInk(
      ModuleKind.expenses,
      Theme.of(context).brightness,
    );

    return OpsModuleScaffold(
      atmosphere: ModuleKind.expenses,
      title: 'Conveyance',
      subtitle: 'Trips and reimbursements',
      onFabPressed: () {
        showOpsFormSheet(
          context: context,
          builder: (_) => const ExpenseFormPage(),
        );
      },
      fabTooltip: 'Add conveyance',
      heroTrailing: AppSearchFilterBar(
        controller: _searchController,
        hintText: 'Search conveyance...',
        padding: EdgeInsets.zero,
        activeFilterCount: expensesState.listFilters.activeCount,
        onChanged: (value) {
          setState(() {});
          _searchDebounce?.cancel();
          _searchDebounce = Timer(const Duration(milliseconds: 350), () {
            ref.read(expensesProvider.notifier).setListSearch(value);
          });
        },
        onClear: () {
          _searchDebounce?.cancel();
          _searchController.clear();
          ref.read(expensesProvider.notifier).setListSearch(null);
          setState(() {});
        },
        onFilterTap: () => _showExpenseFilterSheet(context),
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
              Tab(text: 'Unpaid'),
              Tab(text: 'Paid'),
              Tab(text: 'All'),
            ],
            onTap: (index) {
              final statuses = ['unpaid', 'paid', null];
              ref
                  .read(expensesProvider.notifier)
                  .setStatusFilter(statuses[index]);
            },
          ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildExpensesList(expensesState, 'unpaid'),
          _buildExpensesList(expensesState, 'paid'),
          _buildExpensesList(expensesState, null),
        ],
      ),
    );
  }

  void _showExpenseFilterSheet(BuildContext context) {
    final expensesState = ref.read(expensesProvider);
    final companiesState = ref.read(companiesProvider);
    final purposesAsync = ref.read(expensePurposesProvider);
    final surfaceColor = AppThemeColors.surfaceColor(context);
    final textPrimary = AppThemeColors.textPrimaryColor(context);
    final textSecondary = AppThemeColors.textSecondaryColor(context);
    final primaryColor = Theme.of(context).colorScheme.primary;
    final borderColor = AppThemeColors.borderColor(context);
    final f = expensesState.listFilters;

    String? selectedCompanyId = f.companyId;
    String? selectedTripType = f.tripType;
    DateTime? dateFrom = f.dateFrom;
    DateTime? dateTo = f.dateTo;
    String? selectedPurposeId = f.purposeId;

    showOpsBottomSheet(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => SingleChildScrollView(
          child: Padding(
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
                        ref
                            .read(expensesProvider.notifier)
                            .clearExpenseSearchAndListFilters();
                        _searchController.clear();
                        setState(() {});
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
                Text(
                  'Company',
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
                  child: SearchableDropdown<Company>(
                    items: companiesState.companies,
                    value: selectedCompanyId != null
                        ? companiesState.companies
                            .where((c) => c.id == selectedCompanyId)
                            .firstOrNull
                        : null,
                    hintText: 'All companies',
                    labelText: '',
                    dropdownColor: surfaceColor,
                    textColor: textPrimary,
                    hintColor: textSecondary,
                    itemLabelBuilder: (c) => c.name,
                    onChanged: (c) {
                      setModalState(() => selectedCompanyId = c?.id);
                    },
                  ),
                ),
                SizedBox(height: AppSpacing.md),
                Text(
                  'Trip type',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: textSecondary,
                  ),
                ),
                SizedBox(height: AppSpacing.xs),
                DropdownButtonFormField<String>(
                  initialValue: selectedTripType,
                  isExpanded: true,
                  decoration: InputDecoration(
                    hintText: 'All types',
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: borderColor),
                    ),
                  ),
                  dropdownColor: surfaceColor,
                  items: const [
                    DropdownMenuItem<String>(
                      value: null,
                      child: Text('All'),
                    ),
                    DropdownMenuItem<String>(
                      value: 'single_trip',
                      child: Text('Single trip'),
                    ),
                    DropdownMenuItem<String>(
                      value: 'round_trip',
                      child: Text('Round trip'),
                    ),
                  ],
                  onChanged: (v) => setModalState(() => selectedTripType = v),
                ),
                SizedBox(height: AppSpacing.md),
                Text(
                  'Date',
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
                      child: _expenseDateFilterButton(
                        context: context,
                        label: 'From',
                        date: dateFrom,
                        textPrimary: textPrimary,
                        textSecondary: textSecondary,
                        borderColor: borderColor,
                        surfaceColor: surfaceColor,
                        onTap: () async {
                          final date = await showBlurDatePicker(
                            context: context,
                            initialDate: dateFrom ?? DateTime.now(),
                            firstDate: DateTime(2020),
                            lastDate: DateTime(2035),
                          );
                          if (date != null) {
                            setModalState(() => dateFrom = date);
                          }
                        },
                        onClear: () => setModalState(() => dateFrom = null),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _expenseDateFilterButton(
                        context: context,
                        label: 'To',
                        date: dateTo,
                        textPrimary: textPrimary,
                        textSecondary: textSecondary,
                        borderColor: borderColor,
                        surfaceColor: surfaceColor,
                        onTap: () async {
                          final date = await showBlurDatePicker(
                            context: context,
                            initialDate: dateTo ?? DateTime.now(),
                            firstDate: DateTime(2020),
                            lastDate: DateTime(2035),
                          );
                          if (date != null) {
                            setModalState(() => dateTo = date);
                          }
                        },
                        onClear: () => setModalState(() => dateTo = null),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: AppSpacing.md),
                Text(
                  'Purpose',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: textSecondary,
                  ),
                ),
                SizedBox(height: AppSpacing.xs),
                purposesAsync.when(
                  data: (purposes) {
                    final active = purposes.where((p) => p.isActive).toList();
                    return DropdownButtonFormField<String>(
                      initialValue: selectedPurposeId,
                      isExpanded: true,
                      decoration: InputDecoration(
                        hintText: 'All purposes',
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: borderColor),
                        ),
                      ),
                      dropdownColor: surfaceColor,
                      items: [
                        const DropdownMenuItem<String>(
                          value: null,
                          child: Text('All'),
                        ),
                        ...active.map(
                          (p) => DropdownMenuItem(
                            value: p.id,
                            child: Text(p.name),
                          ),
                        ),
                      ],
                      onChanged: (v) =>
                          setModalState(() => selectedPurposeId = v),
                    );
                  },
                  loading: () => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Center(
                      child: SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: primaryColor,
                        ),
                      ),
                    ),
                  ),
                  error: (e, st) => Text(
                    'Could not load purposes',
                    style: TextStyle(color: textSecondary, fontSize: 13),
                  ),
                ),
                SizedBox(height: AppSpacing.lg),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () {
                      ref.read(expensesProvider.notifier).setListFilters(
                            ExpenseListFilters(
                              companyId: selectedCompanyId,
                              tripType: selectedTripType,
                              dateFrom: dateFrom,
                              dateTo: dateTo,
                              purposeId: selectedPurposeId,
                            ),
                          );
                      Navigator.pop(context);
                    },
                    child: const Text('Apply Filters'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildExpensesList(ExpensesState state, String? status) {
    final expenses = state.visibleForTab(status);

    return AsyncScreenView(
      isLoading: state.isLoading,
      isRefreshing: state.isRefreshing,
      hasCachedData: state.expenses.isNotEmpty,
      error: state.error,
      isEmpty: expenses.isEmpty,
      onRetry: () => ref.read(expensesProvider.notifier).loadExpenses(),
      emptyTitle: 'No conveyance found',
      emptySubtitle: status != null
          ? 'No $status conveyance matches your search or filters'
          : 'Add a conveyance or adjust filters',
      emptyIcon: Icons.receipt_long,
      emptyButtonText: 'Add conveyance',
      onEmptyAction: () {
        showOpsFormSheet(
          context: context,
          builder: (_) => const ExpenseFormPage(),
        );
      },
      content: RefreshIndicator(
        onRefresh: () => ref.read(expensesProvider.notifier).loadExpenses(),
        child: expenses.isEmpty
            ? ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  SizedBox(height: MediaQuery.sizeOf(context).height * 0.2),
                ],
              )
            : FadeInContent(
                child: ListView.builder(
                  padding: AppThemeColors.listPagePadding.copyWith(
                    bottom: shellNavTop(context) +
                        12 +
                        AppSizes.fabSize +
                        AppSpacing.md,
                  ),
                  physics: const AlwaysScrollableScrollPhysics(),
                  itemCount: expenses.length,
                  itemBuilder: (context, index) {
                    final expense = expenses[index];
                    final company = expense.company?.name.trim() ?? '';
                    final when = expense.date?.toLocal();
                    final dateLabel = when == null ? '' : _expenseDate(when);
                    final from = expense.fromLocation?.trim() ?? '';
                    final to = expense.toLocation?.trim() ?? '';
                    final purpose = expense.purposeSummaryLine;
                    final trip = _expenseTrip(expense);
                    final dark =
                        Theme.of(context).brightness == Brightness.dark;
                    final amountInk = ModuleCardFace.mark(
                      ModuleKind.expenses,
                      dark,
                    );
                    return OpsListCard(
                      staggerIndex: index,
                      title: company.isEmpty ? expense.formattedAmount : company,
                      detail: _ConveyanceCardFacts(
                        date: dateLabel,
                        trip: trip,
                        from: from,
                        to: to,
                        purpose: purpose,
                        body: ModuleCardFace.title(dark),
                        muted: ModuleCardFace.subtitle(dark),
                      ),
                      leading: OpsListCard.iconChip(
                        context,
                        icon: Icons.route_rounded,
                      ),
                      trailing: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          if (company.isNotEmpty)
                            Text(
                              expense.formattedAmount,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                height: 1.1,
                                color: amountInk,
                              ),
                            ),
                          if (company.isNotEmpty) const SizedBox(height: 2),
                          StatusBadge(
                            status: expense.status,
                            type: 'expense',
                            compact: true,
                          ),
                        ],
                      ),
                      onTap: () {
                        showOpsCenterCard<void>(
                          context: context,
                          builder: (_) =>
                              ExpenseDetailPage(expenseId: expense.id),
                        );
                      },
                    );
                  },
                ),
              ),
      ),
    );
  }

}

const _expenseMonths = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

String _expenseDate(DateTime date) {
  final x = date.toLocal();
  return '${_expenseMonths[x.month - 1]} ${x.day}, ${x.year}';
}

String _expenseTrip(Expense expense) {
  if (expense.isRoundTrip) return 'Round';
  if (expense.isSingleTrip) return 'Single';
  final raw = expense.tripType?.trim() ?? '';
  if (raw.isEmpty) return '';
  return raw.replaceAll('_', ' ');
}

class _ConveyanceCardFacts extends StatelessWidget {
  const _ConveyanceCardFacts({
    required this.date,
    required this.trip,
    required this.from,
    required this.to,
    required this.purpose,
    required this.body,
    required this.muted,
  });

  final String date;
  final String trip;
  final String from;
  final String to;
  final String purpose;
  final Color body;
  final Color muted;

  @override
  Widget build(BuildContext context) {
    if (date.isEmpty &&
        trip.isEmpty &&
        from.isEmpty &&
        to.isEmpty &&
        purpose.isEmpty) {
      return const SizedBox.shrink();
    }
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (purpose.isNotEmpty)
          Text(
            purpose,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: body,
              fontSize: 12,
              height: 1.2,
              fontWeight: FontWeight.w600,
            ),
          ),
        if (date.isNotEmpty) _fact('Date', date, labelStyle, valueStyle),
        if (trip.isNotEmpty) _fact('Trip', trip, labelStyle, valueStyle),
        if (from.isNotEmpty) _fact('From', from, labelStyle, valueStyle),
        if (to.isNotEmpty) _fact('To', to, labelStyle, valueStyle),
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
          SizedBox(width: 40, child: Text(label, style: labelStyle)),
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

Widget _expenseDateFilterButton({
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
