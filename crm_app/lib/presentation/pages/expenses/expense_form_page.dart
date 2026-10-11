import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/constants/rbac_page_keys.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/company_model.dart';
import '../../../data/models/expense_model.dart';
import '../../providers/expense_provider.dart';
import '../../providers/company_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/rbac_provider.dart';
import '../../providers/user_provider.dart';
import '../../providers/currency_provider.dart';
import '../../widgets/ops/ops.dart';
import '../../widgets/searchable_dropdown.dart';
import '../../widgets/create_company_dialog.dart';
import '../../widgets/celebration_shell.dart';

class ExpenseFormPage extends ConsumerStatefulWidget {
  final String? expenseId;

  const ExpenseFormPage({super.key, this.expenseId});

  @override
  ConsumerState<ExpenseFormPage> createState() => _ExpenseFormPageState();
}

class _ExpenseFormPageState extends ConsumerState<ExpenseFormPage> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _amountController;
  late TextEditingController _fromLocationController;
  late TextEditingController _toLocationController;
  late TextEditingController _notesController;

  String? _selectedCompanyId;
  String? _selectedCompanyName;
  String? _selectedPurposeId;
  /// When editing an expense whose purpose id is missing from the loaded catalog.
  String? _orphanPurposeLabel;
  String? _selectedTripType;
  String? _selectedStatus;
  DateTime? _selectedDate;
  bool _isLoading = false;
  bool _celebrating = false;
  late ConfettiController _confettiController;

  @override
  void initState() {
    super.initState();
    _confettiController = ConfettiController(
      duration: const Duration(seconds: 3),
    );
    _amountController = TextEditingController();
    _fromLocationController = TextEditingController();
    _toLocationController = TextEditingController();
    _notesController = TextEditingController();
    _selectedTripType = 'single_trip';
    _selectedStatus = 'unpaid';

    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(companiesProvider.notifier).clearFilters();
      ref.read(companiesProvider.notifier).loadCompanies();
      ref.read(usersProvider.notifier).loadUsers();
      ref.read(currenciesProvider.notifier).loadCurrencies();
      ref.read(expensePurposesProvider.future);

      // If editing, load the expense data
      if (widget.expenseId != null) {
        _loadExpense();
      }
    });
  }

  Future<void> _loadExpense() async {
    final expenseAsync = await ref.read(
      expenseDetailProvider(widget.expenseId!).future,
    );
    if (mounted) {
      setState(() {
        _amountController.text = expenseAsync.amount.toString();
        _fromLocationController.text = expenseAsync.fromLocation ?? '';
        _toLocationController.text = expenseAsync.toLocation ?? '';
        _notesController.text = expenseAsync.purpose ?? '';
        _selectedPurposeId = expenseAsync.purposeId;
        _orphanPurposeLabel = expenseAsync.purposeName?.trim().isNotEmpty == true
            ? expenseAsync.purposeName!.trim()
            : null;
        _selectedCompanyId = expenseAsync.companyId;
        final loadedName = expenseAsync.company?.name.trim() ?? '';
        _selectedCompanyName = loadedName.isEmpty ? null : loadedName;
        _selectedTripType = expenseAsync.tripType ?? 'single_trip';
        _selectedStatus = expenseAsync.status;
        _selectedDate = expenseAsync.date;
      });
    }
  }

  @override
  void dispose() {
    _confettiController.dispose();
    _amountController.dispose();
    _fromLocationController.dispose();
    _toLocationController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _showCreateCompanyDialog(BuildContext context) async {
    final result = await showCreateCompanyDialog(context, ref);
    if (result != null && mounted) {
      setState(() => _selectedCompanyId = result);
    }
  }

  Future<void> _pickExpenseCompany(List<Company> companies) async {
    await showSearchPicker<String>(
      context: context,
      title: 'Company',
      items: companies.map((c) => c.id).toList(),
      selected: _selectedCompanyId,
      itemLabel: (id) =>
          companies.where((c) => c.id == id).firstOrNull?.name ?? '',
      searchHint: 'Search companies',
      addLabel: 'Add company',
      onAdd: () => _showCreateCompanyDialog(context),
      onSelected: (value) {
        if (!mounted || value == null) return;
        final picked =
            companies.where((c) => c.id == value).firstOrNull?.name.trim();
        setState(() {
          _selectedCompanyId = value;
          if (picked != null && picked.isNotEmpty) {
            _selectedCompanyName = picked;
          }
        });
      },
    );
  }

  Future<void> _pickPurpose() async {
    final purposes = ref.read(expensePurposesProvider).valueOrNull ?? const [];
    final items = _purposesForDropdown(purposes);
    if (!mounted) return;
    if (items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No purposes are set up yet.')),
      );
      return;
    }
    await showSearchPicker<String>(
      context: context,
      title: 'Purpose',
      items: items.map((p) => p.id).toList(),
      selected: _selectedPurposeId,
      searchHint: 'Search purposes',
      itemLabel: (id) => items.where((e) => e.id == id).firstOrNull?.name ?? '',
      onSelected: (value) {
        if (!mounted || value == null) return;
        setState(() => _selectedPurposeId = value);
      },
    );
  }

  List<ExpensePurpose> _purposesForDropdown(List<ExpensePurpose> api) {
    final active = api.where((p) => p.isActive).toList()
      ..sort((a, b) {
        final ao = a.sortOrder ?? 999;
        final bo = b.sortOrder ?? 999;
        if (ao != bo) return ao.compareTo(bo);
        return a.name.compareTo(b.name);
      });
    final pid = _selectedPurposeId;
    if (pid != null &&
        pid.isNotEmpty &&
        !active.any((p) => p.id == pid)) {
      return [
        ExpensePurpose(
          id: pid,
          name: _orphanPurposeLabel ?? 'Previous selection',
          sortOrder: -1,
          isActive: true,
        ),
        ...active,
      ];
    }
    return active;
  }

  Future<void> _selectDate() async {
    final DateTime? picked = await showBlurDatePicker(
      context: context,
      initialDate: _selectedDate ?? DateTime.now(),
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) {
      setState(() {
        _selectedDate = picked;
      });
    }
  }

  Future<void> _saveExpense() async {
    if (!_formKey.currentState!.validate()) return;

    if (_selectedCompanyId == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Please select a company')));
      return;
    }

    if (_selectedDate == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Please select a date')));
      return;
    }

    if (_selectedPurposeId == null || _selectedPurposeId!.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select a conveyance purpose from the list'),
        ),
      );
      return;
    }

    final notes = _notesController.text.trim();
    final purposeNotes = notes.isEmpty ? null : notes;

    setState(() => _isLoading = true);

    try {
      final amount = double.tryParse(_amountController.text) ?? 0;

      if (widget.expenseId == null) {
        // Get current user ID
        final currentUserId = ref.read(currentUserIdProvider);

        // Create new expense
        await ref
            .read(expensesProvider.notifier)
            .createExpense(
              companyId: _selectedCompanyId!,
              date: _selectedDate!,
              amount: amount,
              amountReturn: null,
              fromLocation: _fromLocationController.text.isEmpty
                  ? null
                  : _fromLocationController.text,
              toLocation: _toLocationController.text.isEmpty
                  ? null
                  : _toLocationController.text,
              purposeId: _selectedPurposeId!.trim(),
              purpose: purposeNotes,
              tripType: _selectedTripType,
              status: _selectedStatus,
              createdByUserId: currentUserId,
            );
        if (mounted) {
          HapticFeedback.mediumImpact();
          setState(() {
            _isLoading = false;
            _celebrating = true;
          });
          _confettiController.play();
          await Future.delayed(const Duration(milliseconds: 2800));
          if (mounted) Navigator.pop(context);
        }
        return;
      } else {
        // Update existing expense
        await ref
            .read(expensesProvider.notifier)
            .updateExpense(
              id: widget.expenseId!,
              companyId: _selectedCompanyId,
              date: _selectedDate,
              amount: amount,
              amountReturn: null,
              fromLocation: _fromLocationController.text.isEmpty
                  ? null
                  : _fromLocationController.text,
              toLocation: _toLocationController.text.isEmpty
                  ? null
                  : _toLocationController.text,
              purposeId: _selectedPurposeId!.trim(),
              purpose: purposeNotes,
              tripType: _selectedTripType,
              status: _selectedStatus,
            );
        ref.invalidate(expenseDetailProvider(widget.expenseId!));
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
      if (mounted && !_celebrating) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isAdmin = ref.watch(rbacModuleAdminProvider(RbacPageKey.expenses));
    final onHero = AppColors.onWash(Theme.of(context).brightness);

    return CelebrationShell(
      celebrating: _celebrating,
      confettiController: _confettiController,
      title: 'Conveyance submitted!',
      message: 'Your conveyance was added successfully.',
      icon: Icons.receipt_long_rounded,
      child: OpsFormScaffold(
      atmosphere: ModuleKind.expenses,
        title: widget.expenseId == null ? 'New Conveyance' : 'Edit Conveyance',
        subtitle: 'Log trip cost and purpose',
        submitLabel: 'Save',
        submitLoading: _isLoading,
        submitEnabled: !_celebrating,
        onSubmit: _saveExpense,
        heroLeading: IconButton(
          tooltip: 'Back',
          icon: Icon(Icons.arrow_back_rounded, color: onHero),
          onPressed: _celebrating ? null : () => Navigator.pop(context),
        ),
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
                  OpsCapsuleWrap(
                    children: [
                      OpsMenuCapsule<String>(
                        icon: Icons.alt_route_rounded,
                        label: 'Trip',
                        value: _selectedTripType,
                        onChanged: (v) => setState(() => _selectedTripType = v),
                        options: const [
                          OpsMenuOption(value: 'single_trip', label: 'Single'),
                          OpsMenuOption(value: 'round_trip', label: 'Round'),
                        ],
                      ),
                      OpsInlineCapsule(
                        icon: Icons.payments_outlined,
                        label: 'Amount',
                        controller: _amountController,
                        hint: '0.00',
                        prefixText: '${AppConstants.currencySymbol} ',
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Amount is required';
                          }
                          if (double.tryParse(value) == null) {
                            return 'Enter a number';
                          }
                          return null;
                        },
                      ),
                      OpsCapsule(
                        icon: Icons.event_rounded,
                        label: 'Date',
                        value: _selectedDate == null
                            ? 'Choose'
                            : '${_selectedDate!.day}/${_selectedDate!.month}/${_selectedDate!.year}',
                        filled: _selectedDate != null,
                        onTap: _selectDate,
                      ),
                      Consumer(
                        builder: (context, ref, _) {
                          final companies = ref.watch(companiesProvider);
                          final listed = companies.companies
                              .where((c) => c.id == _selectedCompanyId)
                              .firstOrNull
                              ?.name
                              .trim();
                          final name = (listed != null && listed.isNotEmpty)
                              ? listed
                              : _selectedCompanyName;
                          return OpsCapsule(
                            icon: Icons.apartment_rounded,
                            label: 'Company',
                            value: (name == null || name.isEmpty)
                                ? 'Choose'
                                : name,
                            filled: name != null && name.isNotEmpty,
                            onTap: () =>
                                _pickExpenseCompany(companies.companies),
                          );
                        },
                      ),
                      Consumer(
                        builder: (context, ref, _) {
                          final asyncPurposes = ref.watch(expensePurposesProvider);
                          final purposeName = asyncPurposes.maybeWhen(
                            data: (purposes) {
                              final items = _purposesForDropdown(purposes);
                              return items
                                  .where((p) => p.id == _selectedPurposeId)
                                  .firstOrNull
                                  ?.name;
                            },
                            orElse: () => null,
                          );
                          return OpsCapsule(
                            icon: Icons.flag_outlined,
                            label: 'Purpose',
                            value: purposeName ?? 'Choose',
                            filled: purposeName != null,
                            onTap: _pickPurpose,
                          );
                        },
                      ),
                    ],
                  ),
                  OpsCapsuleWrap(
                    children: [
                      OpsInlineCapsule(
                        icon: Icons.trip_origin,
                        label: 'From',
                        controller: _fromLocationController,
                        hint: 'Start',
                      ),
                      OpsInlineCapsule(
                        icon: Icons.place_outlined,
                        label: 'To',
                        controller: _toLocationController,
                        hint: 'Destination',
                      ),
                    ],
                  ),
                  if (widget.expenseId != null && isAdmin)
                    OpsMenuCapsule<String>(
                      icon: Icons.payments_outlined,
                      label: 'Status',
                      value: _selectedStatus,
                      onChanged: (v) => setState(() => _selectedStatus = v),
                      options: const [
                        OpsMenuOption(value: 'unpaid', label: 'Unpaid'),
                        OpsMenuOption(value: 'paid', label: 'Paid'),
                      ],
                    ),
                  OpsComposerNote(
                    controller: _notesController,
                    hint: 'Notes, client, or transport',
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
