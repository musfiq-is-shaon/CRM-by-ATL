import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_page_transitions.dart';
import '../../core/theme/app_theme_colors.dart';
import '../../core/theme/module_atmosphere.dart';
import '../../data/models/company_profile_model.dart';
import '../pages/settings/company_profile_edit_page.dart';
import '../pages/settings/edit_profile_page.dart';
import '../providers/auth_provider.dart';
import '../providers/shift_provider.dart';
import '../providers/rbac_provider.dart' show companyProfileEditAllowedProvider;
import '../providers/company_profile_provider.dart';
import 'app_semantic_pill.dart';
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

  String _titleCase(String raw) {
    final text = raw.trim();
    if (text.isEmpty) return 'User';
    return text
        .split(RegExp(r'[\s_]+'))
        .where((part) => part.isNotEmpty)
        .map(
          (part) =>
              part[0].toUpperCase() + part.substring(1).toLowerCase(),
        )
        .join(' ');
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;
    final canEditCompanyProfile = ref.watch(companyProfileEditAllowedProvider);
    final companyState = ref.watch(companyProfileProvider);
    final company = companyState.profile;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = ModuleCardFace.title(dark);
    final muted = ModuleCardFace.subtitle(dark);

    final profileName = user?.name ?? 'User';
    final email = _dash(user?.email);
    final phone = _dash(user?.phone);
    final role = _titleCase(user?.role ?? 'user');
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
        CRMCard(
          padding: const EdgeInsets.fromLTRB(16, 16, 8, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AvatarWidget(name: profileName, size: 64),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            profileName,
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w600,
                              letterSpacing: -0.3,
                              height: 1.1,
                              color: ink,
                            ),
                          ),
                          const SizedBox(height: 8),
                          AppSemanticPill(label: role),
                          const SizedBox(height: 8),
                          Text(
                            shiftLabel,
                            style: TextStyle(
                              fontSize: 13,
                              height: 1.3,
                              color: muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  _EditButton(
                    tooltip: 'Edit profile',
                    onPressed: () async {
                      final ok = await Navigator.of(context).push<bool>(
                        AppPageRoute(builder: (_) => const EditProfilePage()),
                      );
                      if (ok == true && mounted) setState(() {});
                    },
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Divider(height: 1, color: ModuleCardFace.edge(ModuleKind.settings, dark)),
              const SizedBox(height: 6),
              _ContactRow(icon: Icons.mail_outline_rounded, value: email),
              _ContactRow(icon: Icons.phone_outlined, value: phone),
            ],
          ),
        ),
        const SizedBox(height: 12),
        CRMCard(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const _Mark(icon: Icons.apartment_rounded),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Company',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            letterSpacing: -0.2,
                            color: ink,
                          ),
                        ),
                        Text(
                          'Organization',
                          style: TextStyle(fontSize: 12, color: muted),
                        ),
                      ],
                    ),
                  ),
                  if (canEditCompanyProfile && company != null)
                    _EditButton(
                      tooltip: 'Edit company',
                      onPressed: () async {
                        final ok = await Navigator.of(context).push<bool>(
                          AppPageRoute(
                            builder: (_) =>
                                CompanyProfileEditPage(initial: company),
                          ),
                        );
                        if (ok == true && mounted) {
                          await ref.read(companyProfileProvider.notifier).load();
                        }
                      },
                    ),
                ],
              ),
              const SizedBox(height: 8),
              _buildCompanyBody(
                context,
                companyState: companyState,
                company: company,
                ink: ink,
                muted: muted,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCompanyBody(
    BuildContext context, {
    required CompanyProfileState companyState,
    required CompanyProfile? company,
    required Color ink,
    required Color muted,
  }) {
    if (companyState.isLoading && company == null) {
      return const Padding(
        padding: EdgeInsets.fromLTRB(0, 16, 8, 8),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (companyState.error != null && company == null) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(0, 12, 8, 4),
        child: Text(
          companyState.error!,
          style: TextStyle(
            color: Theme.of(context).colorScheme.error,
            fontSize: 14,
          ),
        ),
      );
    }

    if (company == null) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(0, 12, 8, 4),
        child: Text(
          'No company data loaded.',
          style: TextStyle(color: muted),
        ),
      );
    }

    final facts = <(String, String)>[
      ('Name', _dash(company.name)),
      ('Industry', _dash(company.industry)),
      ('Location', _locationLine(company.city, company.country)),
      ('Address', _dash(company.address)),
      ('Website', _dash(company.website)),
      ('Email', _dash(company.email)),
      ('Phone', _dash(company.phone)),
      ('Tax ID', _dash(company.taxId)),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final fact in facts)
          _FactRow(label: fact.$1, value: fact.$2, ink: ink, muted: muted),
        if ((company.description ?? '').trim().isNotEmpty) ...[
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppThemeColors.backgroundColor(context),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                company.description!.trim(),
                style: TextStyle(fontSize: 14, height: 1.4, color: ink),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _EditButton extends StatelessWidget {
  const _EditButton({required this.tooltip, required this.onPressed});

  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      visualDensity: VisualDensity.compact,
      icon: Icon(
        Icons.edit_outlined,
        size: 20,
        color: ModuleCardFace.mark(ModuleKind.settings, dark),
      ),
    );
  }
}

class _Mark extends StatelessWidget {
  const _Mark({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final mark = ModuleCardFace.mark(ModuleKind.settings, dark);
    return Container(
      width: 36,
      height: 36,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: mark.withValues(alpha: dark ? 0.18 : 0.12),
      ),
      child: Icon(icon, size: 18, color: mark),
    );
  }
}

class _ContactRow extends StatelessWidget {
  const _ContactRow({required this.icon, required this.value});

  final IconData icon;
  final String value;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = ModuleCardFace.title(dark);
    final muted = ModuleCardFace.subtitle(dark);
    final empty = value == '—';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(icon, size: 18, color: muted),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: empty ? muted : ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FactRow extends StatelessWidget {
  const _FactRow({
    required this.label,
    required this.value,
    required this.ink,
    required this.muted,
  });

  final String label;
  final String value;
  final Color ink;
  final Color muted;

  @override
  Widget build(BuildContext context) {
    final empty = value == '—';
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 8, 8, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 84,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: muted,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                height: 1.3,
                color: empty ? muted : ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
