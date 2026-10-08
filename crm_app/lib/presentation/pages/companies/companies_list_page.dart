import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../../core/theme/app_page_transitions.dart';
import '../../providers/company_provider.dart';
import '../../providers/user_provider.dart';
import '../../providers/currency_provider.dart';
import '../../widgets/loading_widget.dart';
import '../../widgets/app_search_filter_bar.dart';
import '../../widgets/list_page_state.dart';
import '../../widgets/create_company_dialog.dart';
import '../../widgets/ops/ops.dart';
import 'company_detail_page.dart';

class CompaniesListPage extends ConsumerStatefulWidget {
  final bool openCreateDialog;

  const CompaniesListPage({super.key, this.openCreateDialog = false});

  @override
  ConsumerState<CompaniesListPage> createState() => _CompaniesListPageState();
}

class _CompaniesListPageState extends ConsumerState<CompaniesListPage> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(companiesProvider.notifier).loadCompanies();
      ref.read(usersProvider.notifier).loadUsers();
      ref.read(currenciesProvider.notifier).loadCurrencies();
      // Open create dialog if requested
      if (widget.openCreateDialog) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _showCreateCompanyDialog(context);
        });
      }
    });
  }

  @override
  void dispose() {
    _searchFocusNode.unfocus();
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
    final companiesState = ref.watch(companiesProvider);

    final primaryColor = Theme.of(context).colorScheme.primary;

    return OpsModuleScaffold(
      atmosphere: ModuleKind.companies,
      title: 'Companies',
      subtitle: 'Accounts & KAMs',
      heroTrailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          OpsModuleScaffold.heroIconButton(
            context: context,
            icon: Icons.add,
            tooltip: 'Add company',
            onPressed: () {
              _dismissKeyboard();
              _showCreateCompanyDialog(context);
            },
          ),
          AppSearchFilterBar(
            controller: _searchController,
            focusNode: _searchFocusNode,
            hintText: 'Search companies...',
            padding: EdgeInsets.zero,
            onChanged: (value) {
              ref.read(companiesProvider.notifier).setSearchQuery(value);
            },
            onClear: () {
              _searchController.clear();
              ref.read(companiesProvider.notifier).setSearchQuery(null);
              setState(() {});
            },
            onFilterTap: () {
              _dismissKeyboard();
              _showFilterDialog(context);
            },
          ),
        ],
      ),
      body: AsyncScreenView(
              isLoading: companiesState.isLoading,
              isRefreshing: companiesState.isRefreshing,
              hasCachedData: companiesState.companies.isNotEmpty,
              error: companiesState.error,
              isEmpty: companiesState.filteredCompanies.isEmpty,
              onRetry: () => ref
                  .read(companiesProvider.notifier)
                  .loadCompanies(refresh: true),
              emptyTitle: 'No companies found',
              emptySubtitle: 'Add your first company to get started',
              emptyIcon: Icons.business_outlined,
              content: RefreshIndicator(
                onRefresh: () => ref
                    .read(companiesProvider.notifier)
                    .loadCompanies(refresh: true),
                child: FadeInContent(
                  child: ListView.builder(
                    padding: AppThemeColors.listPagePadding,
                    physics: const AlwaysScrollableScrollPhysics(),
                    itemCount: companiesState.filteredCompanies.length,
                    itemBuilder: (context, index) {
                      final company = companiesState.filteredCompanies[index];
                      final location = [company.location, company.country]
                          .where((e) => e != null && e.isNotEmpty)
                          .join(', ');
                      final subtitleParts = <String>[
                        if (location.isNotEmpty) location,
                        if (company.kamUser != null)
                          'KAM: ${company.kamUser!.name}',
                      ];
                      return OpsListCard(
                        staggerIndex: index,
                        title: company.name,
                        subtitle: subtitleParts.isEmpty
                            ? null
                            : subtitleParts.join(' · '),
                        leading: OpsListCard.iconChip(
                          context,
                          icon: Icons.business_outlined,
                          color: primaryColor,
                        ),
                        onTap: () {
                          _openPage(
                            CompanyDetailPage(companyId: company.id),
                          );
                        },
                      );
                    },
                  ),
                ),
              ),
      ),
    );
  }

  void _showFilterDialog(BuildContext context) {
    final companiesState = ref.read(companiesProvider);
    final usersState = ref.read(usersProvider);
    final textPrimary = AppThemeColors.textPrimaryColor(context);
    final textSecondary = AppThemeColors.textSecondaryColor(context);
    final primaryColor = Theme.of(context).colorScheme.primary;

    String? selectedCountry = companiesState.countryFilter;
    String? selectedKamUserId = companiesState.kamUserIdFilter;

    showOpsBottomSheet(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => Padding(
          padding: AppThemeColors.pagePaddingAll,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Filter Companies',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: textPrimary,
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      ref.read(companiesProvider.notifier).clearFilters();
                      Navigator.pop(context);
                    },
                    child: Text(
                      'Clear All',
                      style: TextStyle(color: primaryColor),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Text(
                'Country',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilterChip(
                    label: const Text('All'),
                    selected:
                        selectedCountry == null || selectedCountry!.isEmpty,
                    onSelected: (selected) {
                      setModalState(() => selectedCountry = null);
                    },
                    selectedColor: primaryColor.withValues(alpha: 0.2),
                    checkmarkColor: primaryColor,
                  ),
                  ...companiesState.availableCountries.map(
                    (country) => FilterChip(
                      label: Text(country),
                      selected: selectedCountry == country,
                      onSelected: (selected) {
                        setModalState(
                          () => selectedCountry = selected ? country : null,
                        );
                      },
                      selectedColor: primaryColor.withValues(alpha: 0.2),
                      checkmarkColor: primaryColor,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Text(
                'KAM (Key Account Manager)',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilterChip(
                    label: const Text('All'),
                    selected:
                        selectedKamUserId == null || selectedKamUserId!.isEmpty,
                    onSelected: (selected) {
                      setModalState(() => selectedKamUserId = null);
                    },
                    selectedColor: primaryColor.withValues(alpha: 0.2),
                    checkmarkColor: primaryColor,
                  ),
                  ...usersState.users.map(
                    (user) => FilterChip(
                      label: Text(user.name),
                      selected: selectedKamUserId == user.id,
                      onSelected: (selected) {
                        setModalState(
                          () => selectedKamUserId = selected ? user.id : null,
                        );
                      },
                      selectedColor: primaryColor.withValues(alpha: 0.2),
                      checkmarkColor: primaryColor,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    ref
                        .read(companiesProvider.notifier)
                        .setCountryFilter(selectedCountry);
                    ref
                        .read(companiesProvider.notifier)
                        .setKamUserFilter(selectedKamUserId);
                    Navigator.pop(context);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryColor,
                    foregroundColor:
                        Theme.of(context).colorScheme.onPrimary,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text('Apply Filters'),
                ),
              ),
              SizedBox(height: MediaQuery.of(context).viewInsets.bottom),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showCreateCompanyDialog(BuildContext context) async {
    await showCreateCompanyDialog(context, ref);
  }
}
