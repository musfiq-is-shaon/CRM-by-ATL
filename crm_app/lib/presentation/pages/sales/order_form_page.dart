import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../../data/models/sale_model.dart';
import '../../../data/models/user_model.dart';
import '../../../data/repositories/order_repository.dart';
import '../../providers/auth_provider.dart';
import '../../providers/company_provider.dart';
import '../../providers/order_provider.dart';
import '../../providers/sale_provider.dart';
import '../../providers/user_provider.dart';
import '../../widgets/ops/ops.dart';
import '../../widgets/searchable_dropdown.dart';

String _formatOrderDateYmd(DateTime d) {
  return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

/// Create [OrderFormPage] after a deal is **Closed Won**, or pick any Closed Won deal.
///
/// Orders require a linked Closed Won sale (`salesId`); there is no standalone order.
class OrderFormPage extends ConsumerStatefulWidget {
  /// When set, the deal is fixed and fields are prefilled from the funnel.
  final Sale? closedWonSale;

  const OrderFormPage({super.key, this.closedWonSale});

  @override
  ConsumerState<OrderFormPage> createState() => _OrderFormPageState();
}

class _OrderFormPageState extends ConsumerState<OrderFormPage> {
  static const _kAllowedAttachmentExts = <String>[
    'pdf',
    'jpg',
    'jpeg',
    'png',
    'svg',
  ];

  final _formKey = GlobalKey<FormState>();
  final _detailsController = TextEditingController();
  final _revenueController = TextEditingController();
  final _listScrollController = ScrollController();
  final _assignFieldKey = GlobalKey();

  String? _companyId;
  String? _saleId;
  Sale? _pickedSale;
  String? _assignToId;
  DateTime? _confirmed;
  DateTime? _delivery;
  bool _submitting = false;
  String? _attachmentFileName;
  String? _attachmentData;

  bool get _dealLocked => widget.closedWonSale != null;

  Sale? get _effectiveSale => widget.closedWonSale ?? _pickedSale;

  static bool _isClosedWon(Sale s) => s.status == 'closed_won';

  @override
  void initState() {
    super.initState();
    final fromDeal = widget.closedWonSale;
    if (fromDeal != null) {
      _applyPrefillFromSale(fromDeal);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(companiesProvider.notifier).loadCompanies();
      ref.read(usersProvider.notifier).loadUsers();
      ref.read(salesProvider.notifier).loadSales();
    });
  }

  void _applyPrefillFromSale(Sale s) {
    _companyId = s.companyId;
    _saleId = s.id;
    _pickedSale = _dealLocked ? null : s;

    final lines = <String>[s.prospect];
    if (s.nextAction != null && s.nextAction!.trim().isNotEmpty) {
      lines.add('Next action (from deal): ${s.nextAction}');
    }
    _detailsController.text = lines.join('\n');

    if (s.expectedRevenue != null) {
      final r = s.expectedRevenue!;
      _revenueController.text =
          r == r.roundToDouble() ? r.toStringAsFixed(0) : r.toString();
    }

    _confirmed = DateTime.now();
    _delivery = s.expectedClosingDate ??
        DateTime.now().add(const Duration(days: 14));

    final kam = s.company?.kamUserId;
    final me = ref.read(authProvider).user?.id;
    _assignToId = (kam != null && kam.isNotEmpty) ? kam : me;
  }

  @override
  void dispose() {
    _listScrollController.dispose();
    _detailsController.dispose();
    _revenueController.dispose();
    super.dispose();
  }

  void _scrollAssignIntoView() {
    final ctx = _assignFieldKey.currentContext;
    if (ctx == null || !ctx.mounted) return;
    Scrollable.ensureVisible(
      ctx,
      alignment: 0.35,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _pickDate({
    required DateTime? current,
    required void Function(DateTime) onPick,
  }) async {
    final d = await showBlurDatePicker(
      context: context,
      initialDate: current ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2040),
    );
    if (d != null) onPick(d);
  }

  Future<void> _pickClosedWonDeal(List<Sale> deals) async {
    await showSearchPicker<Sale>(
      context: context,
      title: 'Deal',
      items: deals,
      searchHint: 'Search deals',
      isSelected: (sale) => sale.id == _pickedSale?.id,
      itemLabel: (sale) {
        final company = sale.company?.name ?? 'Company';
        return '${sale.prospect} · $company';
      },
      onSelected: (sale) {
        if (!mounted || sale == null) return;
        setState(() {
          _pickedSale = sale;
          _applyPrefillFromSale(sale);
        });
      },
    );
  }

  Future<void> _pickAssignee(List<User> users) async {
    _scrollAssignIntoView();
    await showSearchPicker<User>(
      context: context,
      title: 'Assign to',
      items: users,
      selected: users.where((u) => u.id == _assignToId).firstOrNull,
      searchHint: 'Search by name or email',
      allowClear: true,
      isSelected: (user) => user.id == _assignToId,
      itemLabel: (user) => '${user.name} (${user.email})',
      onSelected: (user) {
        if (!mounted) return;
        setState(() => _assignToId = user?.id);
      },
    );
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final sale = _effectiveSale;
    if (sale == null || !_isClosedWon(sale)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Orders require a Closed Won deal. Select one or close a deal as Won first.',
          ),
        ),
      );
      return;
    }
    if (_companyId == null || _companyId!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Company is missing for this deal')),
      );
      return;
    }
    if (_saleId == null || _saleId!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Linked deal is required')),
      );
      return;
    }

    setState(() => _submitting = true);
    try {
      await ref.read(orderRepositoryProvider).createOrder(
            companyId: _companyId!,
            salesId: _saleId,
            orderDetails: _detailsController.text.trim(),
            revenue: double.tryParse(_revenueController.text.trim()),
            orderConfirmationDate: _confirmed,
            deliveryDate: _delivery,
            assignTo: _assignToId,
            statusChangeNote: null,
            changedByUserId: ref.read(authProvider).user?.id,
            attachmentFileName: _attachmentFileName,
            attachmentData: _attachmentData,
            // API: sync linked funnel deal to Closed Won when the order is created (Postman).
            finalizeCloseWon: _saleId != null && _saleId!.isNotEmpty,
            closedWonStatus: 'closed_won',
          );
      if (mounted) {
        await ref.read(ordersProvider.notifier).loadOrders();
        await ref.read(salesProvider.notifier).loadSales();
        if (mounted) Navigator.pop(context, true);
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

  Future<void> _pickAttachment() async {
    final r = await FilePicker.platform.pickFiles(
      withData: true,
      type: FileType.custom,
      allowedExtensions: _kAllowedAttachmentExts,
    );
    if (r == null || r.files.isEmpty) return;
    final f = r.files.first;
    final bytes = f.bytes;
    if (bytes == null) return;
    final dataUrl = _buildDataUrlForFile(f.name, bytes);
    if (dataUrl == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unsupported file type. Use PDF/JPG/JPEG/PNG/SVG.'),
        ),
      );
      return;
    }
    setState(() {
      _attachmentFileName = f.name;
      _attachmentData = dataUrl;
    });
  }

  String? _buildDataUrlForFile(String fileName, List<int> bytes) {
    final ext = fileName.split('.').last.toLowerCase().trim();
    final mime = switch (ext) {
      'pdf' => 'application/pdf',
      'jpg' || 'jpeg' => 'image/jpeg',
      'png' => 'image/png',
      'svg' => 'image/svg+xml',
      _ => '',
    };
    if (mime.isEmpty) return null;
    final b64 = base64Encode(bytes);
    return 'data:$mime;base64,$b64';
  }

  @override
  Widget build(BuildContext context) {
    final usersState = ref.watch(usersProvider);
    final salesState = ref.watch(salesProvider);
    final textSecondary = AppThemeColors.textSecondaryColor(context);

    final closedWonSales =
        salesState.sales.where(_isClosedWon).toList(growable: false);

    return OpsFormScaffold(
      atmosphere: ModuleKind.sales,
      title: 'New Order',
      subtitle: 'Orders require a Closed Won deal',
      submitLabel: 'Save',
      submitLoading: _submitting,
      submitEnabled: _effectiveSale != null,
      onSubmit: _submit,
      body: Form(
        key: _formKey,
        child: ListView(
          controller: _listScrollController,
          shrinkWrap: OpsFormSheetScope.isSheet(context),
          primary: OpsFormSheetScope.isSheet(context) ? false : null,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            OpsComposer(
              children: [
                if (_effectiveSale != null)
                  OpsComposerTitle(
                    controller: _detailsController,
                    hint: 'Product or service',
                    validator: (v) =>
                        v == null || v.trim().isEmpty ? 'Required' : null,
                  ),
                if (!_dealLocked && closedWonSales.isEmpty)
                  Text(
                    'No Closed Won deals yet. Mark a deal as Closed Won in the funnel first.',
                    style: TextStyle(color: textSecondary, fontSize: 13),
                  )
                else
                  OpsCapsuleWrap(
                    children: [
                      OpsCapsule(
                        icon: Icons.handshake_outlined,
                        label: 'Deal',
                        value: _effectiveSale == null
                            ? 'Choose'
                            : '${_effectiveSale!.prospect}${_effectiveSale!.company?.name == null ? '' : ' · ${_effectiveSale!.company!.name}'}',
                        filled: _effectiveSale != null,
                        onTap: _dealLocked
                            ? null
                            : () => _pickClosedWonDeal(closedWonSales),
                      ),
                      if (_effectiveSale != null) ...[
                        OpsInlineCapsule(
                          icon: Icons.payments_outlined,
                          label: 'Revenue',
                          controller: _revenueController,
                          hint: '0',
                          prefixText: '${AppConstants.currencySymbol} ',
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                        ),
                        OpsCapsule(
                          key: _assignFieldKey,
                          icon: Icons.person_outline_rounded,
                          label: 'Assign',
                          value: () {
                            final user = usersState.users
                                .where((u) => u.id == _assignToId)
                                .firstOrNull;
                            return user?.name ?? 'Optional';
                          }(),
                          filled: _assignToId != null,
                          onTap: () => _pickAssignee(usersState.users),
                        ),
                        OpsCapsule(
                          icon: Icons.event_available_outlined,
                          label: 'Confirmed',
                          value: _confirmed == null
                              ? 'Choose'
                              : _formatOrderDateYmd(_confirmed!),
                          filled: _confirmed != null,
                          onTap: () => _pickDate(
                            current: _confirmed,
                            onPick: (d) => setState(() => _confirmed = d),
                          ),
                        ),
                        OpsCapsule(
                          icon: Icons.local_shipping_outlined,
                          label: 'Delivery',
                          value: _delivery == null
                              ? 'Choose'
                              : _formatOrderDateYmd(_delivery!),
                          filled: _delivery != null,
                          onTap: () => _pickDate(
                            current: _delivery,
                            onPick: (d) => setState(() => _delivery = d),
                          ),
                        ),
                        if (_attachmentFileName != null &&
                            _attachmentFileName!.isNotEmpty)
                          PopupMenuButton<String>(
                            padding: EdgeInsets.zero,
                            onSelected: (action) {
                              if (action == 'replace') {
                                _pickAttachment();
                              } else {
                                setState(() {
                                  _attachmentFileName = null;
                                  _attachmentData = null;
                                });
                              }
                            },
                            itemBuilder: (context) => const [
                              PopupMenuItem(
                                value: 'replace',
                                child: Text('Replace'),
                              ),
                              PopupMenuItem(
                                value: 'remove',
                                child: Text('Remove'),
                              ),
                            ],
                            child: OpsCapsule(
                              icon: Icons.attach_file_rounded,
                              label: 'File',
                              value: _attachmentFileName!,
                              filled: true,
                              menu: true,
                            ),
                          )
                        else
                          OpsCapsule(
                            icon: Icons.attach_file_rounded,
                            label: 'File',
                            value: 'Optional',
                            onTap: _pickAttachment,
                          ),
                      ],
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

