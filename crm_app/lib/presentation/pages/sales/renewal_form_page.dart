import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/company_model.dart';
import '../../../data/models/renewal_model.dart';
import '../../../data/repositories/renewal_repository.dart';
import '../../providers/company_provider.dart';
import '../../providers/renewal_provider.dart';
import '../../widgets/ops/ops.dart';
import '../../widgets/searchable_dropdown.dart';

/// Create a renewal, or pass [renewal] to edit an existing one (same fields + layout).
class RenewalFormPage extends ConsumerStatefulWidget {
  final Renewal? renewal;

  const RenewalFormPage({super.key, this.renewal});

  bool get isEdit => renewal != null;

  @override
  ConsumerState<RenewalFormPage> createState() => _RenewalFormPageState();
}

class _RenewalFormPageState extends ConsumerState<RenewalFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _detailsController = TextEditingController();
  final _sourceController = TextEditingController();
  String? _companyId;
  String _renewalType = 'existing';
  DateTime? _renewalDate;
  bool _submitting = false;

  bool get _isEdit => widget.isEdit;

  @override
  void initState() {
    super.initState();
    final r = widget.renewal;
    if (r != null) {
      _companyId = r.companyId;
      _detailsController.text = r.productDetails ?? '';
      _sourceController.text = r.source ?? '';
      final t = (r.renewalType ?? 'existing').toLowerCase().trim();
      _renewalType = t == 'potential' ? 'potential' : 'existing';
      _renewalDate = r.renewalDate;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(companiesProvider.notifier).loadCompanies();
    });
  }

  @override
  void dispose() {
    _detailsController.dispose();
    _sourceController.dispose();
    super.dispose();
  }

  String _formatYmd(DateTime d) {
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  Future<void> _pickDate() async {
    final d = await showBlurDatePicker(
      context: context,
      initialDate: _renewalDate ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2040),
    );
    if (d != null) setState(() => _renewalDate = d);
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_companyId == null || _companyId!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select a company')),
      );
      return;
    }
    if (_renewalDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pick a renewal date')),
      );
      return;
    }
    setState(() => _submitting = true);
    try {
      if (_isEdit) {
        await ref.read(renewalRepositoryProvider).updateRenewal(
              id: widget.renewal!.id,
              companyId: _companyId,
              productDetails: _detailsController.text.trim(),
              renewalType: _renewalType,
              source: _sourceController.text.trim().isEmpty
                  ? null
                  : _sourceController.text.trim(),
              renewalDate: _renewalDate,
            );
      } else {
        await ref.read(renewalRepositoryProvider).createRenewal(
              companyId: _companyId!,
              productDetails: _detailsController.text.trim(),
              renewalType: _renewalType,
              source: _sourceController.text.trim().isEmpty
                  ? null
                  : _sourceController.text.trim(),
              renewalDate: _renewalDate!,
            );
      }
      if (mounted) {
        ref.read(renewalsProvider.notifier).loadRenewals();
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _pickCompany(List<Company> companies) async {
    await showSearchPicker<Company>(
      context: context,
      title: 'Company',
      items: companies,
      searchHint: 'Search companies',
      isSelected: (company) => company.id == _companyId,
      itemLabel: (company) => company.name,
      onSelected: (company) {
        if (!mounted || company == null) return;
        setState(() => _companyId = company.id);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final companiesState = ref.watch(companiesProvider);
    return OpsFormScaffold(
      atmosphere: ModuleKind.sales,
      title: _isEdit ? 'Edit Renewal' : 'New Renewal',
      subtitle: 'Contract renewal',
      submitLabel: 'Save',
      submitLoading: _submitting,
      onSubmit: _submit,
      body: Form(
        key: _formKey,
        child: ListView(
          shrinkWrap: OpsFormSheetScope.isSheet(context),
          primary: OpsFormSheetScope.isSheet(context) ? false : null,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            OpsComposer(
              children: [
                OpsComposerTitle(
                  controller: _detailsController,
                  hint: 'What is renewing',
                  validator: (v) =>
                      v == null || v.trim().isEmpty ? 'Required' : null,
                ),
                OpsCapsuleWrap(
                  children: [
                    OpsCapsule(
                      icon: Icons.apartment_rounded,
                      label: 'Company',
                      value: companiesState.companies
                              .where((c) => c.id == _companyId)
                              .firstOrNull
                              ?.name ??
                          'Choose',
                      filled: _companyId != null,
                      onTap: () => _pickCompany(companiesState.companies),
                    ),
                    OpsMenuCapsule<String>(
                      icon: Icons.category_outlined,
                      label: 'Type',
                      value: _renewalType,
                      onChanged: (v) => setState(() => _renewalType = v),
                      options: const [
                        OpsMenuOption(value: 'existing', label: 'Existing'),
                        OpsMenuOption(value: 'potential', label: 'Potential'),
                      ],
                    ),
                    OpsInlineCapsule(
                      icon: Icons.source_outlined,
                      label: 'Source',
                      controller: _sourceController,
                      hint: 'Optional',
                    ),
                    OpsCapsule(
                      icon: Icons.event_rounded,
                      label: 'Date',
                      value: _renewalDate == null
                          ? 'Choose'
                          : _formatYmd(_renewalDate!),
                      filled: _renewalDate != null,
                      onTap: _pickDate,
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
