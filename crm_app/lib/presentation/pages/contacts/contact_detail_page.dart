import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/constants/rbac_page_keys.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../../core/theme/design_tokens.dart';
import '../../../data/repositories/company_repository.dart';
import '../../../data/models/contact_model.dart';
import '../../../core/utils/business_card_ocr_canonical.dart';
import '../../../core/utils/company_name_match.dart';
import '../../../core/theme/app_page_transitions.dart';
import '../../providers/contact_provider.dart';
import '../../providers/rbac_provider.dart'
    show rbacAccessDigestProvider, rbacModuleAdminProvider;
import '../../providers/company_provider.dart';
import '../../providers/currency_provider.dart';
import '../../providers/user_provider.dart';
import '../../widgets/loading_widget.dart';
import '../../widgets/crm_card.dart';
import '../../widgets/ops/ops.dart';
import '../../widgets/searchable_dropdown.dart';
import '../../widgets/create_company_dialog.dart';

import 'business_card_scan_flow.dart';

class ContactDetailPage extends ConsumerWidget {
  final String contactId;

  const ContactDetailPage({super.key, required this.contactId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(rbacAccessDigestProvider);
    ref.watch(rbacModuleAdminProvider(RbacPageKey.contacts));
    final contactsState = ref.watch(contactsProvider);
    final companiesState = ref.watch(companiesProvider);
    final contact = contactsState.contacts
        .where((c) => c.id == contactId)
        .firstOrNull;
    final companyName =
        contact?.companyDisplayName(companiesState.companies);

    final textPrimary = AppThemeColors.textPrimaryColor(context);
    final primaryColor = Theme.of(context).colorScheme.primary;
    final onHero = AppColors.onWash(Theme.of(context).brightness);

    final role = contact?.designation?.trim();
    final heroSubtitle = contact == null
        ? null
        : [
            (role == null || role.isEmpty) ? 'No role' : role,
            companyName ?? 'No company',
          ].join(' · ');

    return OpsModuleScaffold(
      atmosphere: ModuleKind.contacts,
      title: contact?.name ?? 'Contact',
      subtitle: heroSubtitle,
      heroLeading: IconButton(
        tooltip: 'Back',
        icon: Icon(Icons.arrow_back, color: onHero),
        onPressed: () => Navigator.pop(context),
      ),
      heroTrailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Edit contact',
            icon: Icon(Icons.edit_outlined, color: onHero),
            onPressed: contact != null
                ? () {
                    Navigator.push(
                      context,
                      AppPageRoute(
                        builder: (context) => ContactFormPage(contact: contact),
                      ),
                    );
                  }
                : null,
          ),
          IconButton(
            tooltip: 'Delete contact',
            icon: Icon(Icons.delete_outline, color: onHero),
            onPressed: contact != null
                ? () => _showDeleteConfirmation(context, ref, contact)
                : null,
          ),
        ],
      ),
      body: contact == null
          ? const DetailSkeleton()
          : SingleChildScrollView(
              padding: AppThemeColors.pagePaddingAll,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _ActionButton(
                          icon: Icons.phone,
                          label: 'Call',
                          primaryColor: primaryColor,
                          textPrimary: textPrimary,
                          onTap: contact.mobile != null
                              ? () => _makeCall(contact.mobile!)
                              : null,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: _ActionButton(
                          icon: Icons.email,
                          label: 'Email',
                          primaryColor: primaryColor,
                          textPrimary: textPrimary,
                          onTap: contact.email != null
                              ? () => _sendEmail(contact.email!)
                              : null,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
    );
  }

  void _showDeleteConfirmation(
    BuildContext context,
    WidgetRef ref,
    Contact contact,
  ) {
    final surfaceColor = AppThemeColors.surfaceColor(context);
    final textPrimary = AppThemeColors.textPrimaryColor(context);
    final textSecondary = AppThemeColors.textSecondaryColor(context);
    final cs = Theme.of(context).colorScheme;

    showBlurDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: surfaceColor,
        title: Text('Delete Contact', style: TextStyle(color: textPrimary)),
        content: Text(
          'Are you sure you want to delete "${contact.name}"? This action cannot be undone.',
          style: TextStyle(color: textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel', style: TextStyle(color: textSecondary)),
          ),
          TextButton(
            onPressed: () async {
              await ref.read(contactsProvider.notifier).deleteContact(contact.id);
              if (context.mounted) {
                Navigator.pop(context); // Close dialog
                Navigator.pop(context); // Back to list
              }
            },
            child: Text('Delete', style: TextStyle(color: cs.error)),
          ),
        ],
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

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final Color primaryColor;
  final Color textPrimary;

  const _ActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
    required this.primaryColor,
    required this.textPrimary,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final enabled = onTap != null;
    final bg = enabled ? primaryColor : cs.surfaceContainerHighest;
    final fg =
        enabled ? cs.onPrimary : cs.onSurface.withValues(alpha: 0.45);
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.md),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 22),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: fg, size: 20),
              const SizedBox(width: AppSpacing.xs),
              Text(
                label,
                style: TextStyle(
                  color: fg,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ContactFormPage extends ConsumerStatefulWidget {
  final Contact? contact;
  final CanonicalBusinessCardContact? initialScan;

  const ContactFormPage({super.key, this.contact, this.initialScan});

  @override
  ConsumerState<ContactFormPage> createState() => _ContactFormPageState();
}

class _ContactFormPageState extends ConsumerState<ContactFormPage> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameController;
  late TextEditingController _emailController;
  late TextEditingController _mobileController;
  late TextEditingController _designationController;
  String? _selectedCompanyId;
  bool _isLoading = false;
  String? _ocrCompanySuggestion;
  String? _fromCardName;
  String? _fromCardCompany;
  String? _ocrCompanyLocationSuggestion;
  List<CompanyNameMatchCandidate> _ocrSimilarCompanies = [];

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.contact?.name ?? '');
    _emailController = TextEditingController(text: widget.contact?.email ?? '');
    _mobileController = TextEditingController(
      text: widget.contact?.mobile ?? '',
    );
    _designationController = TextEditingController(
      text: widget.contact?.designation ?? '',
    );
    _selectedCompanyId = widget.contact?.companyId;

    // Preload dropdown data in parallel so create-company opens instantly.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final loads = <Future<void>>[
        ref.read(currenciesProvider.notifier).loadCurrencies(),
        ref.read(usersProvider.notifier).loadUsers(),
      ];
      if (ref.read(companiesProvider).companies.isEmpty) {
        loads.add(ref.read(companiesProvider.notifier).loadCompanies());
      }
      await Future.wait(loads);
      final scan = widget.initialScan;
      if (scan != null && mounted) {
        await _applyBusinessCardScan(scan);
      }
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _mobileController.dispose();
    _designationController.dispose();
    super.dispose();
  }

  Future<void> _showCreateCompanyDialog(
    BuildContext context, {
    String? initialName,
    String? initialLocation,
  }) async {
    final result = await showCreateCompanyDialog(
      context,
      ref,
      initialName: initialName,
      initialLocation: initialLocation,
    );
    if (result != null && result.isNotEmpty) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      setState(() {
        _selectedCompanyId = result;
        _ocrCompanySuggestion = null;
        _ocrCompanyLocationSuggestion = null;
        _ocrSimilarCompanies = [];
      });
    }
  }

  Future<void> _applyBusinessCardScan(CanonicalBusinessCardContact card) async {
    if (card.name != null) _nameController.text = card.name!;
    if (card.designation != null) {
      _designationController.text = card.designation!;
    }
    if (card.mobile != null) _mobileController.text = card.mobile!;
    if (card.email != null) _emailController.text = card.email!;

    final matchResult = await ref
        .read(companyRepositoryProvider)
        .matchCompaniesByName(card.companyName);

    setState(() {
      _fromCardName = card.name;
      _fromCardCompany = card.companyName;
      _ocrCompanySuggestion = card.companyName;
      _ocrCompanyLocationSuggestion = card.companyLocation;
      _ocrSimilarCompanies = matchResult.suggestions;
      if (matchResult.autoSelectId != null) {
        _selectedCompanyId = matchResult.autoSelectId;
        _ocrSimilarCompanies = [];
        _ocrCompanySuggestion = null;
      }
    });

    if (!mounted) return;

    final filled = card.toFieldMap().entries
        .where((e) => e.value != null)
        .map((e) => e.key)
        .join(', ');

    if (matchResult.autoSelectId == null && card.companyName != null) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      if (matchResult.hasSuggestions) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Filled $filled. Similar spellings found for "${card.companyName}" — tap one below.',
            ),
            duration: const Duration(seconds: 5),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Filled $filled. Company "${card.companyName}" not found — tap + on Company to create it.',
            ),
            duration: const Duration(seconds: 5),
            action: SnackBarAction(
              label: 'Create',
              onPressed: () {
                ScaffoldMessenger.of(context).hideCurrentSnackBar();
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (!mounted) return;
                  _showCreateCompanyDialog(
                    context,
                    initialName: card.companyName,
                    initialLocation: card.companyLocation,
                  );
                });
              },
            ),
          ),
        );
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Filled from card: $filled')),
      );
    }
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
          await _applyBusinessCardScan(card);
        }
      },
    );
  }

  Future<void> _saveContact() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      if (widget.contact == null) {
        // Create new contact
        if (_selectedCompanyId == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Please select a company')),
          );
          setState(() => _isLoading = false);
          return;
        }

        await ref
            .read(contactsProvider.notifier)
            .createContact(
              name: _nameController.text,
              companyId: _selectedCompanyId!,
              email: _emailController.text.isEmpty
                  ? null
                  : _emailController.text,
              mobile: _mobileController.text.isEmpty
                  ? null
                  : _mobileController.text,
              designation: _designationController.text.isEmpty
                  ? null
                  : _designationController.text,
            );
      } else {
        // Update existing contact
        await ref
            .read(contactsProvider.notifier)
            .updateContact(
              id: widget.contact!.id,
              name: _nameController.text,
              email: _emailController.text.isEmpty
                  ? null
                  : _emailController.text,
              mobile: _mobileController.text.isEmpty
                  ? null
                  : _mobileController.text,
              designation: _designationController.text.isEmpty
                  ? null
                  : _designationController.text,
            );
      }

      if (mounted) {
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final surfaceColor = ModuleCardFace.fieldFill(ModuleKind.contacts, dark);
    final textPrimary = ModuleCardFace.title(dark);
    final textSecondary = ModuleCardFace.subtitle(dark);
    final cs = Theme.of(context).colorScheme;
    final onHero = AppColors.onWash(Theme.of(context).brightness);

    return OpsFormScaffold(
      atmosphere: ModuleKind.contacts,
      title: widget.contact == null ? 'New Contact' : 'Edit Contact',
      subtitle: 'Person details',
      submitLabel: 'Save',
      submitLoading: _isLoading,
      onSubmit: _saveContact,
      heroLeading: IconButton(
        tooltip: 'Back',
        icon: Icon(Icons.arrow_back_rounded, color: onHero),
        onPressed: () => Navigator.pop(context),
      ),
      heroTrailing: IconButton(
        tooltip: 'Scan business card',
        onPressed: _isLoading ? null : _scanBusinessCard,
        icon: Icon(Icons.document_scanner_outlined, color: onHero),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          shrinkWrap: OpsFormSheetScope.isSheet(context),
          primary: OpsFormSheetScope.isSheet(context) ? false : null,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            if ((_fromCardName != null && _fromCardName!.trim().isNotEmpty) ||
                (_fromCardCompany != null &&
                    _fromCardCompany!.trim().isNotEmpty))
              OpsFormSection(
                title: 'From card',
                children: [
                  if (_fromCardName != null && _fromCardName!.trim().isNotEmpty)
                    Text(
                      _fromCardName!,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: textPrimary,
                      ),
                    ),
                  if (_fromCardCompany != null &&
                      _fromCardCompany!.trim().isNotEmpty)
                    Text(
                      _fromCardCompany!,
                      style: TextStyle(fontSize: 14, color: textSecondary),
                    ),
                  if (_ocrSimilarCompanies.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      children: _ocrSimilarCompanies.map((candidate) {
                        return ActionChip(
                          label: Text(
                            candidate.name,
                            style: TextStyle(
                              fontSize: 13,
                              color: textPrimary,
                            ),
                          ),
                          backgroundColor: surfaceColor,
                          side: BorderSide(
                            color: cs.outline.withValues(alpha: 0.4),
                          ),
                          onPressed: () {
                            setState(() {
                              _selectedCompanyId = candidate.id;
                              _ocrCompanySuggestion = null;
                              _ocrCompanyLocationSuggestion = null;
                              _ocrSimilarCompanies = [];
                            });
                          },
                        );
                      }).toList(),
                    ),
                  ],
                ],
              ),
            OpsComposer(
              children: [
                OpsComposerTitle(
                  controller: _nameController,
                  hint: 'Contact name',
                  textCapitalization: TextCapitalization.words,
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Name is required';
                    }
                    return null;
                  },
                ),
                Consumer(
                  builder: (context, ref, _) {
                    final companies = ref.watch(companiesProvider).companies;
                    final name = companies
                        .where((c) => c.id == _selectedCompanyId)
                        .firstOrNull
                        ?.name;
                    return OpsCapsuleWrap(
                      children: [
                        OpsCapsule(
                          icon: Icons.apartment_rounded,
                          label: 'Company',
                          value: name ?? 'Choose',
                          filled: name != null,
                          onTap: () async {
                            await showSearchPicker<String>(
                              context: context,
                              title: 'Company',
                              items: companies.map((c) => c.id).toList(),
                              selected: _selectedCompanyId,
                              itemLabel: (id) =>
                                  companies
                                      .where((c) => c.id == id)
                                      .firstOrNull
                                      ?.name ??
                                  '',
                              searchHint: 'Search companies',
                              addLabel: 'Add company',
                              onAdd: () {
                                _showCreateCompanyDialog(
                                  context,
                                  initialName: _ocrCompanySuggestion,
                                  initialLocation:
                                      _ocrCompanyLocationSuggestion,
                                );
                              },
                              onSelected: (value) {
                                if (!mounted || value == null) return;
                                setState(() {
                                  _selectedCompanyId = value;
                                  _ocrCompanySuggestion = null;
                                  _ocrCompanyLocationSuggestion = null;
                                  _ocrSimilarCompanies = [];
                                });
                              },
                            );
                          },
                        ),
                        OpsInlineCapsule(
                          icon: Icons.badge_outlined,
                          label: 'Role',
                          controller: _designationController,
                          hint: 'Manager',
                        ),
                        OpsInlineCapsule(
                          icon: Icons.phone_outlined,
                          label: 'Mobile',
                          controller: _mobileController,
                          hint: '+880',
                          keyboardType: TextInputType.phone,
                        ),
                        OpsInlineCapsule(
                          icon: Icons.mail_outline,
                          label: 'Email',
                          controller: _emailController,
                          hint: 'name@company.com',
                          keyboardType: TextInputType.emailAddress,
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
