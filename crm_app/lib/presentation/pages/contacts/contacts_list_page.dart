import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/utils/async_load_helper.dart';
import '../../../core/constants/rbac_page_keys.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../../core/theme/app_page_transitions.dart';
import '../../../data/models/company_model.dart';
import '../../providers/contact_provider.dart';
import '../../providers/rbac_provider.dart'
    show rbacAccessDigestProvider, rbacModuleAdminProvider;
import '../../providers/company_provider.dart';
import '../../widgets/avatar_widget.dart';
import '../../widgets/loading_widget.dart';
import '../../widgets/searchable_dropdown.dart';
import '../../widgets/app_search_filter_bar.dart';
import '../../widgets/list_page_state.dart';
import '../../widgets/ops/ops.dart';
import 'business_card_scan_flow.dart';
import 'contact_detail_page.dart';

class ContactsListPage extends ConsumerStatefulWidget {
  const ContactsListPage({super.key});

  @override
  ConsumerState<ContactsListPage> createState() => _ContactsListPageState();
}

class _ContactsListPageState extends ConsumerState<ContactsListPage> {
  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(contactsProvider.notifier).loadContacts();
      ref.read(companiesProvider.notifier).loadCompanies();
    });
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(rbacAccessDigestProvider);
    ref.watch(rbacModuleAdminProvider(RbacPageKey.contacts));
    final contactsState = ref.watch(contactsProvider);
    final companiesState = ref.watch(companiesProvider);

    ref.listen<String?>(
      contactsProvider.select((s) => s.error),
      (previous, next) {
        if (next != null &&
            next != previous &&
            contactsState.contacts.isNotEmpty) {
          showRefreshErrorSnackBar(context, next);
        }
      },
    );

    final cs = Theme.of(context).colorScheme;
    final primaryColor = cs.primary;
    final secondaryColor = cs.tertiary;

    return OpsModuleScaffold(
      atmosphere: ModuleKind.contacts,
      title: 'Contacts',
      subtitle: 'People',
      heroTrailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          OpsModuleScaffold.heroIconButton(
            context: context,
            icon: Icons.document_scanner_outlined,
            tooltip: 'Scan business card',
            onPressed: _scanBusinessCard,
          ),
          OpsModuleScaffold.heroIconButton(
            context: context,
            icon: Icons.add,
            tooltip: 'Add contact',
            onPressed: _openAddContact,
          ),
          AppSearchFilterBar(
            controller: _searchController,
            hintText: 'Search contacts...',
            padding: EdgeInsets.zero,
            onChanged: (value) {
              setState(() {});
              _searchDebounce?.cancel();
              _searchDebounce = Timer(const Duration(milliseconds: 350), () {
                ref.read(contactsProvider.notifier).setSearchQuery(
                      value.trim().isEmpty ? null : value.trim(),
                    );
              });
            },
            onClear: () {
              _searchController.clear();
              ref.read(contactsProvider.notifier).setSearchQuery(null);
              setState(() {});
            },
            onFilterTap: () => _showFilterDialog(context),
          ),
        ],
      ),
      body: AsyncScreenView(
              isLoading: contactsState.isLoading,
              isRefreshing: contactsState.isRefreshing,
              hasCachedData: contactsState.contacts.isNotEmpty,
              error: contactsState.error,
              isEmpty: contactsState.filteredContacts.isEmpty,
              onRetry: () => ref
                  .read(contactsProvider.notifier)
                  .loadContacts(refresh: true),
              emptyTitle: contactsState.searchQuery != null &&
                      contactsState.searchQuery!.isNotEmpty
                  ? 'No results found'
                  : 'No contacts yet',
              emptySubtitle: contactsState.searchQuery != null &&
                      contactsState.searchQuery!.isNotEmpty
                  ? 'Try a different search or clear filters'
                  : 'Add your first contact to get started',
              emptyIcon: Icons.people_outline,
              emptyButtonText: contactsState.searchQuery == null ||
                      contactsState.searchQuery!.isEmpty
                  ? 'Add Contact'
                  : null,
              onEmptyAction: contactsState.searchQuery == null ||
                      contactsState.searchQuery!.isEmpty
                  ? _openAddContact
                  : null,
              content: Builder(
                builder: (context) {
                  final companies = companiesState.companies;
                  final sorted = [...contactsState.filteredContacts]..sort(
                      (a, b) {
                        final ac = a.companyDisplayName(companies) ?? '';
                        final bc = b.companyDisplayName(companies) ?? '';
                        return ac.compareTo(bc);
                      },
                    );
                  return RefreshIndicator(
                    onRefresh: () => ref
                        .read(contactsProvider.notifier)
                        .loadContacts(refresh: true),
                    child: FadeInContent(
                      child: ListView.builder(
                        padding: AppThemeColors.listPagePadding,
                        physics: const AlwaysScrollableScrollPhysics(),
                        itemCount: sorted.length,
                        itemBuilder: (context, index) {
                          final contact = sorted[index];
                          final companyName = contact.companyDisplayName(
                            companies,
                          );
                          final designation = contact.designation?.trim();
                          final facts = <String>[
                            if (designation != null && designation.isNotEmpty)
                              designation,
                            companyName ?? 'No company',
                          ];
                          return OpsListCard(
                            staggerIndex: index,
                            title: contact.name,
                            subtitle: facts.join(' · '),
                            leading: AvatarWidget(
                              name: contact.name,
                              size: 40,
                            ),
                            showChevron: false,
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _ContactActionIcon(
                                  icon: Icons.phone_outlined,
                                  color: primaryColor,
                                  tooltip: 'Call',
                                  onPressed: contact.mobile != null
                                      ? () => _makeCall(contact.mobile!)
                                      : null,
                                ),
                                _ContactActionIcon(
                                  icon: Icons.email_outlined,
                                  color: secondaryColor,
                                  tooltip: 'Email',
                                  onPressed: contact.email != null
                                      ? () => _sendEmail(contact.email!)
                                      : null,
                                ),
                              ],
                            ),
                            onTap: () {
                              Navigator.push(
                                context,
                                AppPageRoute(
                                  builder: (context) =>
                                      ContactDetailPage(contactId: contact.id),
                                ),
                              );
                            },
                          );
                        },
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }

  void _openAddContact() {
    showOpsFormSheet(
      context: context,
      builder: (_) => const ContactFormPage(),
    );
  }

  Future<void> _scanBusinessCard() async {
    await BusinessCardScanFlow.showSourceSheet(
      context,
      onSource: (source) async {
        final card = await BusinessCardScanFlow.pickAndExtract(
          context,
          source: source,
        );
        if (card != null && mounted) {
          await Navigator.push(
            context,
            AppPageRoute(
              builder: (context) => ContactFormPage(initialScan: card),
              fullscreenDialog: true,
            ),
          );
        }
      },
    );
  }

  void _showFilterDialog(BuildContext context) {
    final contactsState = ref.read(contactsProvider);
    final companiesState = ref.read(companiesProvider);
    final surfaceColor = AppThemeColors.surfaceColor(context);
    final textPrimary = AppThemeColors.textPrimaryColor(context);
    final textSecondary = AppThemeColors.textSecondaryColor(context);
    final primaryColor = Theme.of(context).colorScheme.primary;

    String? selectedCompanyId = contactsState.companyIdFilter;

    showOpsBottomSheet(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(context).viewInsets.bottom + 20,
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.7,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          'Filter Contacts',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: textPrimary,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          ref.read(contactsProvider.notifier).clearFilters();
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
                    'Company',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    decoration: BoxDecoration(
                      color: surfaceColor,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: textSecondary.withValues(alpha: 0.3)),
                    ),
                    child: SearchableDropdown<Company>(
                      items: companiesState.companies,
                      value: selectedCompanyId != null
                          ? companiesState.companies
                                .where((c) => c.id == selectedCompanyId)
                                .firstOrNull
                          : null,
                      hintText: 'All Companies',
                      labelText: 'Company',
                      dropdownColor: surfaceColor,
                      textColor: textPrimary,
                      hintColor: textSecondary,
                      itemLabelBuilder: (company) => company.name,
                      onChanged: (company) {
                        setModalState(() => selectedCompanyId = company?.id);
                      },
                    ),
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () {
                        ref
                            .read(contactsProvider.notifier)
                            .setCompanyFilter(selectedCompanyId);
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
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _makeCall(String phone) async {
    final uri = Uri(scheme: 'tel', path: phone);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  Future<void> _sendEmail(String email) async {
    final uri = Uri(scheme: 'mailto', path: email);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }
}

class _ContactActionIcon extends StatelessWidget {
  const _ContactActionIcon({
    required this.icon,
    required this.color,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final Color color;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: color.withValues(alpha: enabled ? 0.14 : 0.08),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Icon(
              icon,
              size: 20,
              color: enabled ? color : color.withValues(alpha: 0.35),
            ),
          ),
        ),
      ),
    );
  }
}
