import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../../core/theme/design_tokens.dart';
import '../../../data/models/company_model.dart';
import '../../providers/company_provider.dart';
import '../../providers/user_provider.dart';
import '../../widgets/crm_card.dart';
import '../../widgets/app_section_header.dart';
import '../../widgets/loading_widget.dart';
import '../../widgets/ops/ops.dart';

class CompanyDetailPage extends ConsumerWidget {
  final String companyId;

  const CompanyDetailPage({super.key, required this.companyId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final companiesState = ref.watch(companiesProvider);
    final company = companiesState.companies
        .where((c) => c.id == companyId)
        .firstOrNull;

    final textPrimary = AppThemeColors.textPrimaryColor(context);
    final textSecondary = AppThemeColors.textSecondaryColor(context);
    final cs = Theme.of(context).colorScheme;
    final primaryColor = cs.primary;
    final onHero = AppColors.onWash(Theme.of(context).brightness);

    final place = company?.location?.trim();
    final kam = company?.kamUser?.name.trim();
    final heroSubtitle = company == null
        ? null
        : [
            if (place != null && place.isNotEmpty) place,
            if (kam != null && kam.isNotEmpty) 'KAM: $kam',
          ].join(' · ');

    return OpsModuleScaffold(
      atmosphere: ModuleKind.companies,
      title: company?.name ?? 'Company',
      subtitle: heroSubtitle?.isEmpty == true ? null : heroSubtitle,
      heroLeading: IconButton(
        tooltip: 'Back',
        icon: Icon(Icons.arrow_back, color: onHero),
        onPressed: () {
          FocusManager.instance.primaryFocus?.unfocus();
          Navigator.pop(context);
        },
      ),
      heroBottom: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          IconButton(
            tooltip: 'Edit company',
            icon: Icon(Icons.edit_outlined, color: onHero),
            onPressed: company != null
                ? () {
                    _showEditCompanyDialog(context, ref, company);
                  }
                : null,
          ),
          IconButton(
            tooltip: 'Delete company',
            icon: Icon(Icons.delete_outline, color: onHero),
            onPressed: company != null
                ? () {
                    _showDeleteConfirmation(context, ref, company);
                  }
                : null,
          ),
        ],
      ),
      body: company == null
          ? const DetailSkeleton()
          : SingleChildScrollView(
              padding: AppThemeColors.pagePaddingAll,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppSectionHeader(title: 'Company Information'),
                  const SizedBox(height: AppSpacing.sm),
                  CRMCard(
                    child: Column(
                      children: [
                        _buildInfoRow(
                          Icons.location_on_outlined,
                          'Location',
                          company.location != null &&
                                  company.location!.trim().isNotEmpty
                              ? company.location!
                              : '—',
                          primaryColor,
                          textPrimary,
                          textSecondary,
                        ),
                        _buildInfoRow(
                          Icons.public_outlined,
                          'Country',
                          company.country != null &&
                                  company.country!.trim().isNotEmpty
                              ? company.country!
                              : '—',
                          primaryColor,
                          textPrimary,
                          textSecondary,
                        ),
                        _buildInfoRow(
                          Icons.calendar_today_outlined,
                          'Created',
                          company.createdAt != null
                              ? _formatDate(company.createdAt!)
                              : '—',
                          primaryColor,
                          textPrimary,
                          textSecondary,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildInfoRow(
    IconData icon,
    String label,
    String value,
    Color primaryColor,
    Color textPrimary,
    Color textSecondary,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.xs),
            decoration: BoxDecoration(
              color: primaryColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: Icon(icon, color: primaryColor, size: 20),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(fontSize: 12, color: textSecondary),
                ),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 14,
                    color: textPrimary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }

  void _showEditCompanyDialog(
    BuildContext context,
    WidgetRef ref,
    Company company,
  ) {
    final surfaceColor = AppThemeColors.surfaceColor(context);
    final textPrimary = AppThemeColors.textPrimaryColor(context);
    final usersState = ref.read(usersProvider);
    final nameController = TextEditingController(text: company.name);
    final locationController = TextEditingController(text: company.location);
    final countryController = TextEditingController(text: company.country);
    String? selectedKamUserId = company.kamUserId;

    final textSecondary = AppThemeColors.textSecondaryColor(context);

    showBlurDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: surfaceColor,
          title: Text('Edit Company', style: TextStyle(color: textPrimary)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  scrollPadding: EdgeInsets.only(
                    bottom: MediaQuery.viewInsetsOf(context).bottom + 180,
                  ),
                  onTapOutside: (_) =>
                      FocusManager.instance.primaryFocus?.unfocus(),
                  controller: nameController,
                  style: TextStyle(color: textPrimary),
                  decoration: InputDecoration(
                    labelText: 'Company Name *',
                    labelStyle: TextStyle(color: textSecondary),
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  scrollPadding: EdgeInsets.only(
                    bottom: MediaQuery.viewInsetsOf(context).bottom + 180,
                  ),
                  onTapOutside: (_) =>
                      FocusManager.instance.primaryFocus?.unfocus(),
                  controller: locationController,
                  style: TextStyle(color: textPrimary),
                  decoration: InputDecoration(
                    labelText: 'Location',
                    labelStyle: TextStyle(color: textSecondary),
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  scrollPadding: EdgeInsets.only(
                    bottom: MediaQuery.viewInsetsOf(context).bottom + 180,
                  ),
                  onTapOutside: (_) =>
                      FocusManager.instance.primaryFocus?.unfocus(),
                  controller: countryController,
                  style: TextStyle(color: textPrimary),
                  decoration: InputDecoration(
                    labelText: 'Country',
                    labelStyle: TextStyle(color: textSecondary),
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  initialValue: selectedKamUserId,
                  decoration: InputDecoration(
                    labelText: 'KAM (Key Account Manager)',
                    labelStyle: TextStyle(color: textSecondary),
                    border: const OutlineInputBorder(),
                  ),
                  dropdownColor: surfaceColor,
                  items: [
                    const DropdownMenuItem(
                      value: null,
                      child: Text('Select KAM'),
                    ),
                    ...usersState.users.map(
                      (user) => DropdownMenuItem(
                        value: user.id,
                        child: Text(
                          user.name,
                          style: TextStyle(color: textPrimary),
                        ),
                      ),
                    ),
                  ],
                  onChanged: (value) {
                    setDialogState(() => selectedKamUserId = value);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('Cancel', style: TextStyle(color: textSecondary)),
            ),
            TextButton(
              onPressed: () async {
                if (nameController.text.isNotEmpty) {
                  await ref
                      .read(companiesProvider.notifier)
                      .updateCompany(
                        id: company.id,
                        name: nameController.text,
                        location: locationController.text.isNotEmpty
                            ? locationController.text
                            : null,
                        country: countryController.text.isNotEmpty
                            ? countryController.text
                            : null,
                        kamUserId: selectedKamUserId,
                      );
                  if (context.mounted) Navigator.pop(context);
                }
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  void _showDeleteConfirmation(
    BuildContext context,
    WidgetRef ref,
    Company company,
  ) {
    final surfaceColor = AppThemeColors.surfaceColor(context);
    final textPrimary = AppThemeColors.textPrimaryColor(context);
    final textSecondary = AppThemeColors.textSecondaryColor(context);
    final cs = Theme.of(context).colorScheme;

    showBlurDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: surfaceColor,
        title: Text('Delete Company', style: TextStyle(color: textPrimary)),
        content: Text(
          'Are you sure you want to delete "${company.name}"? This action cannot be undone.',
          style: TextStyle(color: textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel', style: TextStyle(color: textSecondary)),
          ),
          TextButton(
            onPressed: () async {
              await ref
                  .read(companiesProvider.notifier)
                  .deleteCompany(company.id);
              if (context.mounted) {
                Navigator.pop(context); // Close dialog
                Navigator.pop(context); // Go back to list
              }
            },
            child: Text('Delete', style: TextStyle(color: cs.error)),
          ),
        ],
      ),
    );
  }
}
