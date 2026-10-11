import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/auth_provider.dart';
import 'crm_card.dart';
import 'ops/ops.dart';
import 'searchable_dropdown.dart';
import '../providers/company_provider.dart';
import '../providers/currency_provider.dart';
import '../providers/user_provider.dart';

/// Shows create-company dialog. Required: name, location, country, currency, KAM.
/// Opens immediately; currencies/users load in the background if needed.
Future<String?> showCreateCompanyDialog(
  BuildContext context,
  WidgetRef ref, {
  String? initialName,
  String? initialLocation,
  String? initialCountry,
}) {
  ScaffoldMessenger.of(context).hideCurrentSnackBar();
  return showBlurDialog<String>(
    context: context,
    useRootNavigator: true,
    builder: (_) => _CreateCompanyDialog(
      initialName: initialName,
      initialLocation: initialLocation,
      initialCountry: initialCountry,
    ),
  );
}

class _CreateCompanyDialog extends ConsumerStatefulWidget {
  const _CreateCompanyDialog({
    this.initialName,
    this.initialLocation,
    this.initialCountry,
  });

  final String? initialName;
  final String? initialLocation;
  final String? initialCountry;

  @override
  ConsumerState<_CreateCompanyDialog> createState() =>
      _CreateCompanyDialogState();
}

class _CreateCompanyDialogState extends ConsumerState<_CreateCompanyDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _locationController;
  late final TextEditingController _countryController;

  String? _selectedCurrencyId;
  String? _selectedKamUserId;
  bool _isCreating = false;
  bool _defaultsApplied = false;

  @override
  void initState() {
    super.initState();
    final split = _splitLocationAndCountry(
      widget.initialLocation,
      initialCountry: widget.initialCountry,
    );
    _nameController = TextEditingController(text: widget.initialName ?? '');
    _locationController = TextEditingController(text: split.location ?? '');
    _countryController = TextEditingController(text: split.country ?? '');

    WidgetsBinding.instance.addPostFrameCallback((_) => _ensureLookupData());
  }

  void _ensureLookupData() {
    final currencies = ref.read(currenciesProvider);
    final users = ref.read(usersProvider);

    if (currencies.currencies.isEmpty && !currencies.isLoading) {
      ref.read(currenciesProvider.notifier).loadCurrencies();
    }
    if (users.users.isEmpty && !users.isLoading) {
      ref.read(usersProvider.notifier).loadUsers();
    }
  }

  void _applyDefaultsIfNeeded(
    CurrenciesState currenciesState,
    UsersState usersState,
  ) {
    if (_defaultsApplied) return;

    final authState = ref.read(authProvider);
    var changed = false;

    if (_selectedCurrencyId == null && currenciesState.currencies.isNotEmpty) {
      _selectedCurrencyId = currenciesState.currencies.first.id;
      changed = true;
    }

    if (_selectedKamUserId == null) {
      var kamId = authState.user?.id;
      if (kamId != null && !usersState.users.any((u) => u.id == kamId)) {
        kamId = usersState.users.isNotEmpty ? usersState.users.first.id : null;
      }
      kamId ??= usersState.users.isNotEmpty ? usersState.users.first.id : null;
      if (kamId != null) {
        _selectedKamUserId = kamId;
        changed = true;
      }
    }

    if (changed) {
      _defaultsApplied = true;
      setState(() {});
    } else if (currenciesState.currencies.isNotEmpty &&
        usersState.users.isNotEmpty) {
      _defaultsApplied = true;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _locationController.dispose();
    _countryController.dispose();
    super.dispose();
  }

  Future<void> _pickFromList({
    required String label,
    required List<String> ids,
    required String? selected,
    required String Function(String id) labelFor,
    required ValueChanged<String> onPicked,
  }) async {
    await showSearchPicker<String>(
      context: context,
      title: label,
      items: ids,
      selected: selected,
      searchHint: 'Search $label',
      itemLabel: labelFor,
      onSelected: (value) {
        if (value != null) onPicked(value);
      },
    );
  }

  void _closeDialog([String? companyId]) {
    Navigator.of(context, rootNavigator: true).pop(companyId);
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final kamUserId = _selectedKamUserId;
    final currencyId = _selectedCurrencyId;
    if (kamUserId == null || currencyId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Please wait for currency and KAM to load, or pick them from the lists.',
          ),
        ),
      );
      return;
    }

    setState(() => _isCreating = true);
    try {
      final authState = ref.read(authProvider);
      final created = await ref.read(companiesProvider.notifier).createCompany(
            name: _nameController.text.trim(),
            location: _locationController.text.trim(),
            country: _countryController.text.trim(),
            kamUserId: kamUserId,
            currencyId: currencyId,
            createdByUserId: authState.user?.id,
          );

      if (!mounted) return;

      if (created != null && created.id.isNotEmpty) {
        _closeDialog(created.id);
        return;
      }

      final error = ref.read(companiesProvider).error;
      if (mounted) {
        setState(() => _isCreating = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error ?? 'Failed to create company. Please try again.',
            ),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isCreating = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to create company: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final usersState = ref.watch(usersProvider);
    final currenciesState = ref.watch(currenciesProvider);

    _applyDefaultsIfNeeded(currenciesState, usersState);

    final dark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary = ModuleCardFace.title(dark);
    final textSecondary = ModuleCardFace.subtitle(dark);
    final mark = ModuleCardFace.mark(ModuleKind.companies, dark);
    final face = ModuleCardFace.face(ModuleKind.companies, dark);
    final edge = ModuleCardFace.edge(ModuleKind.companies, dark);

    final currenciesLoading =
        currenciesState.isLoading && currenciesState.currencies.isEmpty;
    final usersLoading = usersState.isLoading && usersState.users.isEmpty;

    return Dialog(
      backgroundColor: face,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: edge),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
        child: ModuleScope(
        kind: ModuleKind.companies,
        child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: 'Close',
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                  icon: Icon(Icons.close_rounded, color: textPrimary),
                  onPressed: _isCreating ? null : () => _closeDialog(),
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
                              'New company',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: textPrimary,
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      Text(
                        'Name, place, and account owner',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: textSecondary, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _nameController,
              onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
              scrollPadding: EdgeInsets.only(
                bottom: MediaQuery.viewInsetsOf(context).bottom + 180,
              ),
              style: TextStyle(
                color: textPrimary,
                fontSize: 26,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.4,
              ),
              decoration: InputDecoration(
                isDense: true,
                hintText: 'Company name',
                hintStyle: TextStyle(
                  color: textSecondary.withValues(alpha: 0.7),
                  fontSize: 26,
                  fontWeight: FontWeight.w600,
                ),
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: EdgeInsets.zero,
              ),
              validator: (value) =>
                  value == null || value.trim().isEmpty
                      ? 'Company name is required'
                      : null,
            ),
            const SizedBox(height: 8),
            OpsCapsuleWrap(
              children: [
                OpsInlineCapsule(
                  icon: Icons.place_outlined,
                  label: 'Location',
                  controller: _locationController,
                  hint: 'City',
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Location is required'
                      : null,
                ),
                OpsInlineCapsule(
                  icon: Icons.public_rounded,
                  label: 'Country',
                  controller: _countryController,
                  hint: 'Country',
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Country is required'
                      : null,
                ),
                OpsCapsule(
                  icon: Icons.payments_outlined,
                  label: 'Currency',
                  value: currenciesLoading
                      ? 'Loading'
                      : () {
                          final currency = currenciesState.currencies
                              .where((c) => c.id == _selectedCurrencyId)
                              .firstOrNull;
                          return currency == null
                              ? 'Choose'
                              : currency.code;
                        }(),
                  filled: _selectedCurrencyId != null,
                  onTap: currenciesLoading
                      ? null
                      : () => _pickFromList(
                            label: 'Currency',
                            ids: currenciesState.currencies
                                .map((c) => c.id)
                                .toList(),
                            selected: _selectedCurrencyId,
                            labelFor: (id) {
                              final currency = currenciesState.currencies
                                  .where((c) => c.id == id)
                                  .firstOrNull;
                              if (currency == null) return '';
                              return '${currency.code} - ${currency.name}';
                            },
                            onPicked: (value) =>
                                setState(() => _selectedCurrencyId = value),
                          ),
                ),
                OpsCapsule(
                  icon: Icons.person_outline_rounded,
                  label: 'KAM',
                  value: usersLoading
                      ? 'Loading'
                      : usersState.users
                              .where((u) => u.id == _selectedKamUserId)
                              .firstOrNull
                              ?.name ??
                          'Choose',
                  filled: _selectedKamUserId != null,
                  onTap: usersLoading
                      ? null
                      : () => _pickFromList(
                            label: 'KAM',
                            ids: usersState.users.map((u) => u.id).toList(),
                            selected: _selectedKamUserId,
                            labelFor: (id) =>
                                usersState.users
                                    .where((u) => u.id == id)
                                    .firstOrNull
                                    ?.name ??
                                '',
                            onPicked: (value) =>
                                setState(() => _selectedKamUserId = value),
                          ),
                ),
              ],
            ),
            if (currenciesLoading || usersLoading)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: LinearProgressIndicator(
                  color: mark,
                  backgroundColor: mark.withValues(alpha: 0.15),
                ),
              ),
            const SizedBox(height: 12),
            Row(
              children: [
                TextButton(
                  onPressed: _isCreating ? null : () => _closeDialog(),
                  child: Text('Cancel', style: TextStyle(color: textSecondary)),
                ),
                const Spacer(),
                FilledButton(
                  onPressed: _isCreating ? null : _submit,
                  style: FilledButton.styleFrom(
                    backgroundColor: mark,
                    foregroundColor: const Color(0xFF16141A),
                    disabledBackgroundColor: mark.withValues(alpha: 0.4),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 22,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: _isCreating
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Color(0xFF16141A),
                          ),
                        )
                      : const Text(
                          'Create',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                ),
              ],
            ),
          ],
        ),
        ),
        ),
      ),
    );
  }
}

({String? location, String? country}) _splitLocationAndCountry(
  String? raw, {
  String? initialCountry,
}) {
  if (initialCountry != null && initialCountry.trim().isNotEmpty) {
    return (location: raw?.trim(), country: initialCountry.trim());
  }

  final text = raw?.trim();
  if (text == null || text.isEmpty) {
    return (location: null, country: null);
  }

  final comma = text.lastIndexOf(',');
  if (comma <= 0 || comma >= text.length - 1) {
    return (location: text, country: null);
  }

  return (
    location: text.substring(0, comma).trim(),
    country: text.substring(comma + 1).trim(),
  );
}
