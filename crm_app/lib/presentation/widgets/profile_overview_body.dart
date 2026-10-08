import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_page_transitions.dart';
import '../../core/theme/app_theme_colors.dart';
import '../pages/settings/company_profile_edit_page.dart';
import '../pages/settings/edit_profile_page.dart';
import '../providers/auth_provider.dart';
import '../providers/shift_provider.dart';
import '../providers/rbac_provider.dart' show companyProfileEditAllowedProvider;
import '../providers/company_profile_provider.dart';
import 'avatar_widget.dart';
import 'crm_card.dart';

/// User + company sections for the Profile screen.
class ProfileOverviewBody extends ConsumerStatefulWidget {
  const ProfileOverviewBody({super.key});

  @override
  ConsumerState<ProfileOverviewBody> createState() =>
      _ProfileOverviewBodyState();
}

class _ProfileOverviewBodyState extends ConsumerState<ProfileOverviewBody> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(companyProfileProvider.notifier).load();
    });
  }

  String _dash(String? s) {
    if (s == null || s.trim().isEmpty) return '—';
    return s.trim();
  }

  String _locationLine(String? city, String? country) {
    final parts = <String>[];
    if (city != null && city.trim().isNotEmpty) parts.add(city.trim());
    if (country != null && country.trim().isNotEmpty) parts.add(country.trim());
    return parts.isEmpty ? '—' : parts.join(', ');
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;
    final canEditCompanyProfile = ref.watch(companyProfileEditAllowedProvider);
    final companyState = ref.watch(companyProfileProvider);
    final company = companyState.profile;

    final textPrimary = AppThemeColors.textPrimaryColor(context);
    final textSecondary = AppThemeColors.textSecondaryColor(context);

    final profileName = user?.name ?? 'User';
    final email = _dash(user?.email);
    final phone = _dash(user?.phone);
    final role = user?.role ?? 'user';
    final shiftAsync = ref.watch(userProfileShiftProvider);
    final shiftLabel = shiftAsync.when(
      skipLoadingOnReload: true,
      data: (w) => w?.timingDisplayLine ?? 'No shift assigned',
      loading: () => 'Loading shift…',
      error: (_, _) => 'Shift unavailable',
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _identityBlock(
          context: context,
          profileName: profileName,
          role: role,
          shiftLabel: shiftLabel,
          email: email,
          phone: phone,
          textPrimary: textPrimary,
          textSecondary: textSecondary,
          onEdit: () async {
            final ok = await Navigator.of(context).push<bool>(
              AppPageRoute(builder: (_) => const EditProfilePage()),
            );
            if (ok == true && mounted) setState(() {});
          },
        ),
        const SizedBox(height: 16),
        _sectionCard(
          context: context,
          title: 'Company',
          subtitle: 'Organization information',
          onEdit: canEditCompanyProfile && company != null
              ? () async {
                  final ok = await Navigator.of(context).push<bool>(
                    AppPageRoute(
                      builder: (_) => CompanyProfileEditPage(initial: company),
                    ),
                  );
                  if (ok == true && mounted) {
                    await ref.read(companyProfileProvider.notifier).load();
                  }
                }
              : null,
          child: _buildCompanyBody(
            context,
            companyState: companyState,
            company: company,
            textPrimary: textPrimary,
            textSecondary: textSecondary,
          ),
        ),
      ],
    );
  }

  Widget _identityBlock({
    required BuildContext context,
    required String profileName,
    required String role,
    required String shiftLabel,
    required String email,
    required String phone,
    required Color textPrimary,
    required Color textSecondary,
    required VoidCallback onEdit,
  }) {
    return CRMCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AvatarWidget(name: profileName, size: 56),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      profileName,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                        color: textPrimary,
                        height: 1.15,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      role,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      shiftLabel,
                      style: TextStyle(fontSize: 13, color: textSecondary),
                    ),
                  ],
                ),
              ),
              TextButton(onPressed: onEdit, child: const Text('Edit')),
            ],
          ),
          const SizedBox(height: 12),
          _kvRow('Email', email, textPrimary, textSecondary),
          _kvRow('Phone', phone, textPrimary, textSecondary),
        ],
      ),
    );
  }

  Widget _buildCompanyBody(
    BuildContext context, {
    required CompanyProfileState companyState,
    required dynamic company,
    required Color textPrimary,
    required Color textSecondary,
  }) {
    if (companyState.isLoading && company == null) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 12),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (companyState.error != null && company == null) {
      return Text(
        companyState.error!,
        style: TextStyle(
          color: Theme.of(context).colorScheme.error,
          fontSize: 14,
        ),
      );
    }

    if (company == null) {
      return Text(
        'No company data loaded.',
        style: TextStyle(color: textSecondary),
      );
    }

    return Column(
      children: [
        _kvRow('Name', _dash(company.name), textPrimary, textSecondary),
        _kvRow('Industry', _dash(company.industry), textPrimary, textSecondary),
        _kvRow(
          'Location',
          _locationLine(company.city, company.country),
          textPrimary,
          textSecondary,
        ),
        _kvRow('Address', _dash(company.address), textPrimary, textSecondary),
        _kvRow('Website', _dash(company.website), textPrimary, textSecondary),
        _kvRow('Email', _dash(company.email), textPrimary, textSecondary),
        _kvRow('Phone', _dash(company.phone), textPrimary, textSecondary),
        _kvRow('Tax ID', _dash(company.taxId), textPrimary, textSecondary),
        if ((company.description ?? '').trim().isNotEmpty)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(top: 10),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppThemeColors.backgroundColor(context),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              company.description!,
              style: TextStyle(
                fontSize: 14,
                color: textPrimary,
                height: 1.35,
              ),
            ),
          ),
      ],
    );
  }

  Widget _sectionCard({
    required BuildContext context,
    required String title,
    required String subtitle,
    required Widget child,
    VoidCallback? onEdit,
  }) {
    final textPrimary = AppThemeColors.textPrimaryColor(context);
    final textSecondary = AppThemeColors.textSecondaryColor(context);

    return CRMCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(fontSize: 12, color: textSecondary),
                    ),
                  ],
                ),
              ),
              if (onEdit != null)
                TextButton(onPressed: onEdit, child: const Text('Edit')),
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }

  Widget _kvRow(
    String label,
    String value,
    Color textPrimary,
    Color textSecondary,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 92,
            child: Text(
              label,
              style: TextStyle(
                color: textSecondary,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                color: textPrimary,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
