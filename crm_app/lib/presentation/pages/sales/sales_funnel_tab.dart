import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../../core/theme/design_tokens.dart';
import '../../../core/theme/app_page_transitions.dart';
import '../../../core/utils/async_load_helper.dart';
import '../../../data/models/company_model.dart';
import '../../../data/models/currency_model.dart';
import '../../../data/models/sale_model.dart';
import '../../../data/models/status_config_model.dart';
import '../../../data/models/user_model.dart';
import '../../../core/constants/rbac_page_keys.dart';
import '../../providers/sale_provider.dart';
import '../../providers/company_provider.dart';
import '../../providers/currency_provider.dart';
import '../../providers/user_provider.dart';
import '../../providers/status_config_provider.dart';
import '../../providers/rbac_provider.dart'
    show rbacAccessDigestProvider, rbacModuleAdminProvider;
import '../../widgets/loading_widget.dart';
import '../../widgets/list_page_state.dart';
import '../../widgets/searchable_dropdown.dart';
import '../../widgets/app_search_filter_bar.dart';
import '../../widgets/crm_card.dart';
import '../../widgets/ops/ops.dart';
import '../../widgets/status_badge.dart';
import 'sale_detail_page.dart';

/// Avoid hundreds of tabs / Wrap chips if the API returns a huge status list.
const int _kMaxDealPipelineStages = 24;

List<String> _normalizeDealPipeline(List<String> raw) {
  final capped = raw.length > _kMaxDealPipelineStages
      ? raw.take(_kMaxDealPipelineStages).toList()
      : List<String>.from(raw);
  if (capped.isEmpty) {
    capped.addAll(List<String>.from(StatusConfig.defaultDealPipelineStatuses));
  }
  return capped;
}

/// Pipeline + list for the **Sales** segment inside [DealsPage].
class SalesFunnelTab extends ConsumerStatefulWidget {
  const SalesFunnelTab({super.key});

  @override
  ConsumerState<SalesFunnelTab> createState() => _SalesFunnelTabState();
}

class _SalesFunnelTabState extends ConsumerState<SalesFunnelTab>
    with TickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounce;
  List<String> _pipelineStatuses =
      List<String>.from(StatusConfig.defaultDealPipelineStatuses);

  // Filter state
  String? _selectedStatus;
  String? _selectedCategory;
  String? _selectedCompanyId;
  String? _selectedRevenueRange;
  String? _selectedKamUserId;
  String _sortBy =
      'createdAt'; // createdAt, expectedClosingDate, expectedRevenue
  bool _sortAscending = false;
  DateTime? _startDate;
  DateTime? _endDate;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: _pipelineStatuses.length + 1,
      vsync: this,
    );
    _tabController.addListener(_onTabIndexChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(salesProvider.notifier).loadSales();
      ref.read(companiesProvider.notifier).loadCompanies();
      ref.read(usersProvider.notifier).loadUsers();
      ref.read(currenciesProvider.notifier).loadCurrencies();
    });
  }

  void _applyTabIndexToProvider() {
    if (!mounted) return;
    final idx = _tabController.index;
    if (idx < 0) return;
    final status = idx < _pipelineStatuses.length
        ? _pipelineStatuses[idx]
        : null;
    ref.read(salesProvider.notifier).setStatusFilter(status);
    if (_selectedStatus != status) {
      setState(() => _selectedStatus = status);
    }
  }

  void _onTabIndexChanged() {
    if (_tabController.indexIsChanging) return;
    _applyTabIndexToProvider();
  }

  bool _samePipeline(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _tabController.removeListener(_onTabIndexChanged);
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AsyncValue<StatusConfig>>(statusConfigProvider, (prev, next) {
      next.whenData((cfg) {
        final source = cfg.salesStatuses.isNotEmpty
            ? cfg.salesStatuses
            : StatusConfig.defaultDealPipelineStatuses;
        final list = _normalizeDealPipeline(List<String>.from(source));
        if (_samePipeline(list, _pipelineStatuses)) return;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          if (_samePipeline(list, _pipelineStatuses)) return;
          // Keep tab index + controller length + _pipelineStatuses in sync.
          final savedIndex = _tabController.index.clamp(
            0,
            _pipelineStatuses.length,
          );
          _tabController.removeListener(_onTabIndexChanged);
          _tabController.dispose();
          _tabController = TabController(
            length: list.length + 1,
            vsync: this,
            initialIndex: savedIndex.clamp(0, list.length),
          );
          _tabController.addListener(_onTabIndexChanged);
          setState(() => _pipelineStatuses = list);
          _applyTabIndexToProvider();
        });
      });
    });

    ref.watch(rbacAccessDigestProvider);
    ref.watch(rbacModuleAdminProvider(RbacPageKey.sales));
    ref.watch(statusConfigProvider);
    final salesState = ref.watch(salesProvider);

    ref.listen<SalesState>(salesProvider, (prev, next) {
      if (next.error != null &&
          prev?.error != next.error &&
          next.sales.isNotEmpty &&
          context.mounted) {
        showRefreshErrorSnackBar(context, next.error!);
      }
    });

    final companiesState = ref.watch(companiesProvider);
    final usersState = ref.watch(usersProvider);

    // Count active filters
    int activeFilterCount = 0;
    if (_selectedCategory != null && _selectedCategory!.isNotEmpty) {
      activeFilterCount++;
    }
    if (_selectedCompanyId != null && _selectedCompanyId!.isNotEmpty) {
      activeFilterCount++;
    }
    if (_selectedRevenueRange != null && _selectedRevenueRange!.isNotEmpty) {
      activeFilterCount++;
    }
    if (_selectedKamUserId != null && _selectedKamUserId!.isNotEmpty) {
      activeFilterCount++;
    }
    if (_startDate != null || _endDate != null) {
      activeFilterCount++;
    }
    if (_sortBy != 'createdAt' || _sortAscending != false) {
      activeFilterCount++;
    }

    final visibleDeals = _visibleDeals(salesState, null);
    final currencies = ref.watch(currenciesProvider).currencies;
    final currencyTotals = _currencyTotals(
      visibleDeals,
      companiesState.companies,
      currencies,
    );
    final countByStatus = <String, int>{};
    for (final sale in visibleDeals) {
      countByStatus[sale.status] = (countByStatus[sale.status] ?? 0) + 1;
    }
    final countInk = AppThemeColors.textTertiaryColor(context);

    return OpsModuleScaffold(
      atmosphere: ModuleKind.sales,
      title: 'Deals',
      titleBeside: currencyTotals.isEmpty
          ? null
          : Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (final total in currencyTotals)
                  _DealCurrencyPill(total: total),
              ],
            ),
      fabTooltip: 'Add',
      onFabPressed: () {
        showOpsFormSheet(
          context: context,
          builder: (_) => const SaleFormPage(),
        );
      },
      heroTrailing: AppSearchFilterBar(
        controller: _searchController,
        hintText: 'Search deals...',
        padding: EdgeInsets.zero,
        activeFilterCount: activeFilterCount,
        onChanged: (value) {
          _searchDebounce?.cancel();
          _searchDebounce = Timer(const Duration(milliseconds: 450), () {
            ref.read(salesProvider.notifier).setListSearchAndReload(value);
          });
          setState(() {});
        },
        onClear: () {
          _searchDebounce?.cancel();
          _searchController.clear();
          ref.read(salesProvider.notifier).setListSearchAndReload(null);
          setState(() {});
        },
        onFilterTap: () => _showFilterSheet(
          context,
          companiesState,
          usersState,
        ),
      ),
      heroBottom: TabBar(
            controller: _tabController,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            padding: EdgeInsets.zero,
            labelPadding: const EdgeInsetsDirectional.only(start: 12, end: 16),
            automaticIndicatorColorAdjustment: false,
            labelColor: ModuleAtmosphere.pageInk(
              ModuleKind.sales,
              Theme.of(context).brightness,
            ),
            unselectedLabelColor: ModuleAtmosphere.pageInk(
              ModuleKind.sales,
              Theme.of(context).brightness,
            ).withValues(alpha: 0.58),
            indicatorColor: ModuleAtmosphere.pageInk(
              ModuleKind.sales,
              Theme.of(context).brightness,
            ),
            indicatorSize: TabBarIndicatorSize.label,
            dividerColor: Colors.transparent,
            tabs: [
              for (final status in _pipelineStatuses)
                _countTab(
                  _dealTabLabel(status),
                  countByStatus[status] ?? 0,
                  countInk,
                ),
              _countTab('All', visibleDeals.length, countInk),
            ],
          ),
      body: TabBarView(
        key: ValueKey('${_pipelineStatuses.join('|')}|all'),
        controller: _tabController,
        children: [
          for (final s in _pipelineStatuses) _buildSalesList(salesState, s),
          _buildSalesList(salesState, null),
        ],
      ),
    );
  }

  Tab _countTab(String label, int count, Color countInk) {
    return Tab(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label),
          const SizedBox(width: 6),
          Text(
            '$count',
            style: TextStyle(
              color: countInk,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  List<_CurrencyTotal> _currencyTotals(
    List<Sale> deals,
    List<Company> companies,
    List<Currency> currencies,
  ) {
    final amounts = <String, double>{};
    final symbols = <String, String>{};
    for (final sale in deals) {
      final currency = _currencyOf(sale, companies, currencies);
      final code = (currency?.code ?? 'BDT').trim().toUpperCase();
      final rawSymbol = currency?.symbol?.trim();
      symbols[code] = (rawSymbol != null && rawSymbol.isNotEmpty)
          ? rawSymbol
          : _symbolFor(code);
      amounts[code] = (amounts[code] ?? 0) + (sale.expectedRevenue ?? 0);
    }
    final codes = amounts.keys.toList()
      ..sort((a, b) {
        const rank = {'BDT': 0, 'USD': 1};
        final byRank = (rank[a] ?? 9).compareTo(rank[b] ?? 9);
        if (byRank != 0) return byRank;
        return a.compareTo(b);
      });
    return [
      for (final code in codes)
        _CurrencyTotal(
          code: code,
          symbol: symbols[code] ?? _symbolFor(code),
          amount: amounts[code] ?? 0,
        ),
    ];
  }

  Currency? _currencyOf(
    Sale sale,
    List<Company> companies,
    List<Currency> currencies,
  ) {
    final embedded = sale.company?.currency;
    if (embedded != null && embedded.code.trim().isNotEmpty) return embedded;
    final companyId = sale.company?.id ?? sale.companyId;
    Company? company;
    if (companyId != null && companyId.isNotEmpty) {
      for (final item in companies) {
        if (item.id == companyId) {
          company = item;
          break;
        }
      }
    }
    final fromCompany = company?.currency;
    if (fromCompany != null && fromCompany.code.trim().isNotEmpty) {
      return fromCompany;
    }
    final currencyId = company?.currencyId ?? sale.company?.currencyId;
    if (currencyId == null || currencyId.isEmpty) return null;
    for (final item in currencies) {
      if (item.id == currencyId) return item;
    }
    return null;
  }

  String _symbolFor(String code) {
    switch (code) {
      case 'USD':
        return '\$';
      case 'EUR':
        return '€';
      case 'GBP':
        return '£';
      case 'BDT':
      default:
        return AppConstants.currencySymbol;
    }
  }

  List<Sale> _visibleDeals(SalesState state, String? status) {
    // Always copy: provider may hold an unmodifiable list; we sort in place below.
    var sales = List<Sale>.from(state.sales);
    if (status != null) {
      sales = sales.where((s) => s.status == status).toList();
    }

    // Search is applied server-side via GET /api/sales?search=

    if (_selectedKamUserId != null && _selectedKamUserId!.isNotEmpty) {
      sales = sales
          .where((s) => s.company?.kamUserId == _selectedKamUserId)
          .toList();
    }

    if (_selectedCompanyId != null && _selectedCompanyId!.isNotEmpty) {
      sales = sales.where((s) => s.companyId == _selectedCompanyId).toList();
    }

    if (_selectedRevenueRange != null && _selectedRevenueRange!.isNotEmpty) {
      sales = sales.where((s) {
        final revenue = s.expectedRevenue ?? 0;
        switch (_selectedRevenueRange) {
          case '0-1000':
            return revenue >= 0 && revenue <= 1000;
          case '1000-5000':
            return revenue > 1000 && revenue <= 5000;
          case '5000-10000':
            return revenue > 5000 && revenue <= 10000;
          case '10000+':
            return revenue > 10000;
          default:
            return true;
        }
      }).toList();
    }

    if (_startDate != null || _endDate != null) {
      sales = sales.where((s) {
        if (s.expectedClosingDate == null) return false;
        if (_startDate != null &&
            s.expectedClosingDate!.isBefore(_startDate!)) {
          return false;
        }
        if (_endDate != null && s.expectedClosingDate!.isAfter(_endDate!)) {
          return false;
        }
        return true;
      }).toList();
    }

    sales.sort((a, b) {
      int comparison;
      switch (_sortBy) {
        case 'expectedClosingDate':
          final aDate = a.expectedClosingDate ?? DateTime(1900);
          final bDate = b.expectedClosingDate ?? DateTime(1900);
          comparison = aDate.compareTo(bDate);
          break;
        case 'expectedRevenue':
          final aRevenue = a.expectedRevenue ?? 0;
          final bRevenue = b.expectedRevenue ?? 0;
          comparison = aRevenue.compareTo(bRevenue);
          break;
        case 'createdAt':
        default:
          final aCreated = a.createdAt ?? DateTime(1900);
          final bCreated = b.createdAt ?? DateTime(1900);
          comparison = aCreated.compareTo(bCreated);
          break;
      }
      return _sortAscending ? comparison : -comparison;
    });
    return sales;
  }

  Widget _buildSalesList(
    SalesState state,
    String? status,
  ) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final mark = ModuleCardFace.mark(ModuleKind.sales, dark);
    final sales = _visibleDeals(state, status);

    return AsyncScreenView(
      isLoading: state.isLoading && state.sales.isEmpty,
      isRefreshing: state.isRefreshing,
      hasCachedData: state.sales.isNotEmpty,
      error: state.error,
      isEmpty: sales.isEmpty,
      onRetry: () => ref.read(salesProvider.notifier).loadSales(),
      emptyTitle: 'No deals found',
      emptySubtitle: status != null
          ? 'No ${status.replaceAll('_', ' ')} deals yet'
          : 'Create your first deal',
      emptyIcon: Icons.trending_up,
      emptyButtonText: 'Add Deal',
      onEmptyAction: () {
        showOpsFormSheet(
          context: context,
          builder: (_) => const SaleFormPage(),
        );
      },
      content: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(statusConfigProvider);
          await ref.read(salesProvider.notifier).loadSales(refresh: true);
        },
        child: FadeInContent(
          child: ListView.builder(
            padding: AppThemeColors.pagePaddingAll,
            physics: const AlwaysScrollableScrollPhysics(),
            itemCount: sales.length,
            itemBuilder: (context, index) {
              final sale = sales[index];
              final subtitleParts = <String>[
                sale.company?.name ?? 'No company',
                if (sale.expectedClosingDate != null)
                  'Close ${_formatDate(sale.expectedClosingDate!)}',
              ];
              return OpsListCard(
                staggerIndex: index,
                title: sale.prospect,
                subtitle: subtitleParts.join(' · '),
                leading: OpsListCard.iconChip(
                  context,
                  icon: Icons.trending_up,
                  color: mark,
                ),
                trailing: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      sale.formattedRevenue,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        height: 1.1,
                        color: mark,
                      ),
                    ),
                    const SizedBox(height: 2),
                    StatusBadge(
                      status: sale.status,
                      type: 'sale',
                      compact: true,
                    ),
                  ],
                ),
                onTap: () {
                  Navigator.push(
                    context,
                    AppPageRoute(
                      builder: (context) => SaleDetailPage(saleId: sale.id),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }

  String _dealTabLabel(String status) {
    if (status.isEmpty) return '—';
    switch (status) {
      case 'closed_won':
        return 'Closed Won';
      case 'closed_lost':
        return 'Closed Lost';
      case 'in_progress':
        return 'In Progress';
      default:
        final t = status.replaceAll('_', ' ');
        if (t.isEmpty) return '—';
        return t[0].toUpperCase() + t.substring(1);
    }
  }

  void _showFilterSheet(
    BuildContext context,
    CompaniesState companiesState,
    UsersState usersState,
  ) {
    final surfaceColor = AppThemeColors.surfaceColor(context);
    final textPrimary = AppThemeColors.textPrimaryColor(context);
    final textSecondary = AppThemeColors.textSecondaryColor(context);
    final borderColor = AppThemeColors.borderColor(context);
    final primaryColor = Theme.of(context).colorScheme.primary;

    String? localSelectedStatus = _selectedStatus;
    String? localSelectedCategory = _selectedCategory;
    String? localSelectedCompanyId = _selectedCompanyId;
    String? localSelectedRevenueRange = _selectedRevenueRange;
    String? localSelectedKamUserId = _selectedKamUserId;
    String localSortBy = _sortBy;
    bool localSortAscending = _sortAscending;
    DateTime? localStartDate = _startDate;
    DateTime? localEndDate = _endDate;

    InputBorder fieldBorder() => OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: borderColor),
        );

    showOpsBottomSheet(
      context: context,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setModalState) => SingleChildScrollView(
          child: Padding(
            padding: EdgeInsets.only(
              left: AppSpacing.md,
              right: AppSpacing.md,
              top: AppSpacing.md,
              bottom:
                  AppSpacing.md + MediaQuery.of(context).viewInsets.bottom,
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
                      onTap: () async {
                        _searchDebounce?.cancel();
                        setState(() {
                          _selectedStatus = null;
                          _selectedCategory = null;
                          _selectedCompanyId = null;
                          _selectedRevenueRange = null;
                          _selectedKamUserId = null;
                          _startDate = null;
                          _endDate = null;
                          _sortBy = 'createdAt';
                          _sortAscending = false;
                        });
                        _searchController.clear();
                        ref.read(salesProvider.notifier).clearFilters();
                        await ref
                            .read(salesProvider.notifier)
                            .clearListApiFiltersAndReload();
                        if (sheetContext.mounted) {
                          Navigator.pop(sheetContext);
                        }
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
                  'Sort by',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: textSecondary,
                  ),
                ),
                SizedBox(height: AppSpacing.xs),
                DropdownButtonFormField<String>(
                  initialValue: localSortBy,
                  isExpanded: true,
                  decoration: InputDecoration(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    border: fieldBorder(),
                    enabledBorder: fieldBorder(),
                  ),
                  dropdownColor: surfaceColor,
                  items: const [
                    DropdownMenuItem(
                      value: 'createdAt',
                      child: Text('Date created'),
                    ),
                    DropdownMenuItem(
                      value: 'expectedClosingDate',
                      child: Text('Closing date'),
                    ),
                    DropdownMenuItem(
                      value: 'expectedRevenue',
                      child: Text('Revenue'),
                    ),
                  ],
                  onChanged: (value) {
                    setModalState(() => localSortBy = value!);
                  },
                ),
                SizedBox(height: AppSpacing.md),
                Text(
                  'Status',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: textSecondary,
                  ),
                ),
                SizedBox(height: AppSpacing.xs),
                DropdownButtonFormField<String>(
                  initialValue: localSelectedStatus,
                  isExpanded: true,
                  decoration: InputDecoration(
                    hintText: 'All statuses',
                    hintStyle: TextStyle(color: textSecondary),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    border: fieldBorder(),
                    enabledBorder: fieldBorder(),
                  ),
                  dropdownColor: surfaceColor,
                  items: [
                    const DropdownMenuItem(value: null, child: Text('All')),
                    ..._pipelineStatuses.map(
                      (s) => DropdownMenuItem(
                        value: s,
                        child: Text(_dealTabLabel(s)),
                      ),
                    ),
                  ],
                  onChanged: (value) {
                    setModalState(() => localSelectedStatus = value);
                  },
                ),
                SizedBox(height: AppSpacing.md),
                Text(
                  'Category',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: textSecondary,
                  ),
                ),
                SizedBox(height: AppSpacing.xs),
                DropdownButtonFormField<String>(
                  initialValue: localSelectedCategory,
                  isExpanded: true,
                  decoration: InputDecoration(
                    hintText: 'All categories',
                    hintStyle: TextStyle(color: textSecondary),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    border: fieldBorder(),
                    enabledBorder: fieldBorder(),
                  ),
                  dropdownColor: surfaceColor,
                  items: const [
                    DropdownMenuItem(value: null, child: Text('All')),
                    DropdownMenuItem(value: 'hot', child: Text('Hot')),
                    DropdownMenuItem(value: 'warm', child: Text('Warm')),
                    DropdownMenuItem(value: 'cold', child: Text('Cold')),
                  ],
                  onChanged: (value) {
                    setModalState(() => localSelectedCategory = value);
                  },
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
                    value: localSelectedCompanyId != null
                        ? companiesState.companies
                            .where((c) => c.id == localSelectedCompanyId)
                            .firstOrNull
                        : null,
                    hintText: 'All companies',
                    labelText: '',
                    dropdownColor: surfaceColor,
                    textColor: textPrimary,
                    hintColor: textSecondary,
                    itemLabelBuilder: (company) => company.name,
                    onChanged: (company) {
                      setModalState(
                        () => localSelectedCompanyId = company?.id,
                      );
                    },
                  ),
                ),
                SizedBox(height: AppSpacing.md),
                Text(
                  'Revenue range',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: textSecondary,
                  ),
                ),
                SizedBox(height: AppSpacing.xs),
                DropdownButtonFormField<String>(
                  initialValue: localSelectedRevenueRange,
                  isExpanded: true,
                  decoration: InputDecoration(
                    hintText: 'All ranges',
                    hintStyle: TextStyle(color: textSecondary),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    border: fieldBorder(),
                    enabledBorder: fieldBorder(),
                  ),
                  dropdownColor: surfaceColor,
                  items: [
                    const DropdownMenuItem(value: null, child: Text('All')),
                    DropdownMenuItem(
                      value: '0-1000',
                      child: Text(
                        '${AppConstants.currencySymbol}0 - '
                        '${AppConstants.currencySymbol}1K',
                      ),
                    ),
                    DropdownMenuItem(
                      value: '1000-5000',
                      child: Text(
                        '${AppConstants.currencySymbol}1K - '
                        '${AppConstants.currencySymbol}5K',
                      ),
                    ),
                    DropdownMenuItem(
                      value: '5000-10000',
                      child: Text(
                        '${AppConstants.currencySymbol}5K - '
                        '${AppConstants.currencySymbol}10K',
                      ),
                    ),
                    DropdownMenuItem(
                      value: '10000+',
                      child: Text('${AppConstants.currencySymbol}10K+'),
                    ),
                  ],
                  onChanged: (value) {
                    setModalState(() => localSelectedRevenueRange = value);
                  },
                ),
                SizedBox(height: AppSpacing.md),
                Text(
                  'KAM',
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
                    value: localSelectedKamUserId != null
                        ? usersState.users
                            .where((u) => u.id == localSelectedKamUserId)
                            .firstOrNull
                        : null,
                    hintText: 'Search by name or email...',
                    labelText: '',
                    dropdownColor: surfaceColor,
                    textColor: textPrimary,
                    hintColor: textSecondary,
                    itemLabelBuilder: (user) =>
                        '${user.name} (${user.email})',
                    onChanged: (user) {
                      setModalState(() => localSelectedKamUserId = user?.id);
                    },
                  ),
                ),
                SizedBox(height: AppSpacing.md),
                Text(
                  'Closing date',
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
                      child: _salesFunnelDateFilterButton(
                        context: context,
                        label: 'From',
                        date: localStartDate,
                        textPrimary: textPrimary,
                        textSecondary: textSecondary,
                        borderColor: borderColor,
                        surfaceColor: surfaceColor,
                        onTap: () async {
                          final date = await showDatePicker(
                            context: context,
                            initialDate: localStartDate ?? DateTime.now(),
                            firstDate: DateTime(2020),
                            lastDate: DateTime(2035),
                          );
                          if (date != null) {
                            setModalState(() => localStartDate = date);
                          }
                        },
                        onClear: () =>
                            setModalState(() => localStartDate = null),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _salesFunnelDateFilterButton(
                        context: context,
                        label: 'To',
                        date: localEndDate,
                        textPrimary: textPrimary,
                        textSecondary: textSecondary,
                        borderColor: borderColor,
                        surfaceColor: surfaceColor,
                        onTap: () async {
                          final date = await showDatePicker(
                            context: context,
                            initialDate: localEndDate ?? DateTime.now(),
                            firstDate: DateTime(2020),
                            lastDate: DateTime(2035),
                          );
                          if (date != null) {
                            setModalState(() => localEndDate = date);
                          }
                        },
                        onClear: () => setModalState(() => localEndDate = null),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: AppSpacing.lg),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () async {
                      setState(() {
                        _selectedStatus = localSelectedStatus;
                        _selectedCategory = localSelectedCategory;
                        _selectedCompanyId = localSelectedCompanyId;
                        _selectedRevenueRange = localSelectedRevenueRange;
                        _selectedKamUserId = localSelectedKamUserId;
                        _startDate = localStartDate;
                        _endDate = localEndDate;
                        _sortBy = localSortBy;
                        _sortAscending = localSortAscending;
                      });
                      ref
                          .read(salesProvider.notifier)
                          .setStatusFilter(localSelectedStatus);
                      ref
                          .read(salesProvider.notifier)
                          .setCategoryFilter(localSelectedCategory);

                      final st = localSelectedStatus;
                      final tabIdx = st == null
                          ? _pipelineStatuses.length
                          : _pipelineStatuses.indexOf(st);
                      if (tabIdx >= 0 && _tabController.index != tabIdx) {
                        _tabController.animateTo(tabIdx);
                      }

                      await ref
                          .read(salesProvider.notifier)
                          .setListCompanyCategoryAndReload(
                            companyId: localSelectedCompanyId,
                            category: localSelectedCategory,
                          );
                      if (sheetContext.mounted) {
                        Navigator.pop(sheetContext);
                      }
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
}

Widget _salesFunnelDateFilterButton({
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

class _CurrencyTotal {
  const _CurrencyTotal({
    required this.code,
    required this.symbol,
    required this.amount,
  });

  final String code;
  final String symbol;
  final double amount;
}

class _DealCurrencyPill extends StatelessWidget {
  const _DealCurrencyPill({required this.total});

  final _CurrencyTotal total;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final tone = _tone(total.code, dark);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: tone.background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(3, 3, 10, 3),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 22,
              height: 22,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: tone.mark,
                shape: BoxShape.circle,
              ),
              child: Text(
                total.symbol,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  height: 1,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              total.code,
              style: TextStyle(
                color: tone.ink,
                fontSize: 12,
                fontWeight: FontWeight.w700,
                height: 1,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              _amount(total.amount),
              style: TextStyle(
                color: tone.ink,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                height: 1,
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _amount(double value) {
    final negative = value < 0;
    final fixed = value.abs().toStringAsFixed(2);
    final parts = fixed.split('.');
    final digits = parts[0];
    final groups = <String>[];
    for (var end = digits.length; end > 0; end -= 3) {
      final start = end - 3 < 0 ? 0 : end - 3;
      groups.add(digits.substring(start, end));
    }
    return '${negative ? '-' : ''}${groups.reversed.join(',')}.${parts[1]}';
  }

  static ({Color background, Color ink, Color mark}) _tone(
    String code,
    bool dark,
  ) {
    switch (code) {
      case 'USD':
        return dark
            ? (
                background: const Color(0xFF3A2228),
                ink: const Color(0xFFFFB4C0),
                mark: const Color(0xFFE11D48),
              )
            : (
                background: const Color(0xFFFDE8EC),
                ink: const Color(0xFFD13B52),
                mark: const Color(0xFFF0627D),
              );
      case 'BDT':
        return dark
            ? (
                background: const Color(0xFF143528),
                ink: const Color(0xFF86EFAC),
                mark: const Color(0xFF16A34A),
              )
            : (
                background: const Color(0xFFE3F8EC),
                ink: const Color(0xFF17803F),
                mark: const Color(0xFF22C55E),
              );
      default:
        return dark
            ? (
                background: const Color(0xFF1A2E4A),
                ink: const Color(0xFF9CC4F5),
                mark: const Color(0xFF3D6294),
              )
            : (
                background: const Color(0xFFE7F0FB),
                ink: const Color(0xFF1D4E89),
                mark: const Color(0xFF3D6AAD),
              );
    }
  }
}
