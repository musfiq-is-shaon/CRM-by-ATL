import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/design_tokens.dart';
import '../../../data/models/approval_document.dart';
import '../../providers/approvals_provider.dart';
import '../../widgets/crm_button.dart';
import '../../widgets/crm_card.dart';
import '../../widgets/crm_text_field.dart';
import '../../widgets/ops/ops.dart';
import 'approval_actions.dart';

class ApprovalDetailPage extends ConsumerStatefulWidget {
  const ApprovalDetailPage({super.key, required this.document});

  final ApprovalDocument document;

  @override
  ConsumerState<ApprovalDetailPage> createState() => _ApprovalDetailPageState();
}

class _ApprovalDetailPageState extends ConsumerState<ApprovalDetailPage> {
  double? _usdToBdt;

  @override
  Widget build(BuildContext context) {
    final document = widget.document;
    final detail = ref.watch(
      approvalDetailProvider((kind: document.kind, id: document.id)),
    );
    final shown = detail.maybeWhen(
      data: (loaded) => loaded.id.isEmpty ? document : loaded,
      orElse: () => document,
    );
    final acting = ref.watch(approvalsProvider).actingId == document.id;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final onHero = AppColors.onWash(Theme.of(context).brightness);
    final muted = ModuleCardFace.subtitle(dark);
    final code = shown.codeLabel;

    return OpsModuleScaffold(
      atmosphere: ModuleKind.leave,
      title: shown.headline,
      subtitle: code.isEmpty ? shown.kind.label : '${shown.kind.label} · $code',
      heroLeading: IconButton(
        tooltip: 'Back',
        icon: Icon(Icons.arrow_back, color: onHero),
        onPressed: () => Navigator.pop(context),
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              children: [
                if (detail.isLoading)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 8),
                    child: LinearProgressIndicator(minHeight: 2),
                  ),
                _LeadCard(document: shown),
                if (shown.lines.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  _LineTable(
                    document: shown,
                    rate: _usdToBdt,
                    onRatePressed: () async {
                      final rate = await _askUsdBdtRate(
                        context,
                        current: _usdToBdt,
                      );
                      if (rate == null || !mounted) return;
                      setState(() => _usdToBdt = rate);
                    },
                  ),
                ],
                if (_totalRows(shown).isNotEmpty) ...[
                  const SizedBox(height: 10),
                  _PriceSummary(document: shown, rate: _usdToBdt),
                ],
                if (_noteText(shown).isNotEmpty) ...[
                  const SizedBox(height: 10),
                  _NotesBlock(document: shown),
                ],
                if (detail.hasError && shown.lines.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      'Some details could not be loaded.',
                      style: uiTextStyle(fontSize: 12, color: muted),
                    ),
                  ),
              ],
            ),
          ),
          _DecisionBar(
            acting: acting,
            onReject: acting
                ? null
                : () async {
                    final done = await rejectApprovalDocument(
                      context,
                      ref,
                      document,
                    );
                    if (done && context.mounted) Navigator.pop(context);
                  },
            onApprove: acting
                ? null
                : () async {
                    final done = await approveApprovalDocument(
                      context,
                      ref,
                      document,
                    );
                    if (done && context.mounted) Navigator.pop(context);
                  },
          ),
        ],
      ),
    );
  }
}

class _LeadCard extends StatelessWidget {
  const _LeadCard({required this.document});

  final ApprovalDocument document;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = ModuleCardFace.title(dark);
    final muted = ModuleCardFace.subtitle(dark);
    final created = _factValue(document, 'Created by');
    final subject = (document.subject ?? '').trim();
    final submitted = (document.dateLabel ?? '').trim();
    final showVendor = document.kind == ApprovalKind.bill ||
        document.kind == ApprovalKind.purchaseOrder;
    final showCustomer = document.kind == ApprovalKind.invoice || showVendor;
    final customer = showCustomer ? (document.party ?? '').trim() : '';
    final vendor = showVendor ? (document.vendor ?? '').trim() : '';
    final due = document.kind == ApprovalKind.invoice ||
            document.kind == ApprovalKind.bill ||
            document.kind == ApprovalKind.purchaseOrder
        ? (document.dueLabel ?? '').trim()
        : '';
    final rows = <(String, String)>[
      if (showVendor && customer.isNotEmpty) ('Customer', customer),
      if (submitted.isNotEmpty) ('Submitted', submitted),
      if (due.isNotEmpty) ('Due date', due),
      if (created != null && created.trim().isNotEmpty)
        ('Created by', created.trim()),
      if (!showVendor && customer.isNotEmpty) ('Customer', customer),
      if (vendor.isNotEmpty) ('Vendor', vendor),
      if (subject.isNotEmpty) ('Subject', subject),
    ];
    if (rows.isEmpty) return const SizedBox.shrink();
    return CRMCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: _FactGrid(rows: rows, ink: ink, muted: muted),
    );
  }
}

String? _factValue(ApprovalDocument document, String label) {
  for (final fact in document.facts) {
    if (fact.label == label && fact.value.trim().isNotEmpty) {
      return fact.value;
    }
  }
  return null;
}

class _FactGrid extends StatelessWidget {
  const _FactGrid({
    required this.rows,
    required this.ink,
    required this.muted,
  });

  final List<(String, String)> rows;
  final Color ink;
  final Color muted;

  @override
  Widget build(BuildContext context) {
    final shorts = <(String, String)>[];
    final longs = <(String, String)>[];
    for (final row in rows) {
      if (_spansRow(row.$1, row.$2)) {
        longs.add(row);
      } else {
        shorts.add(row);
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < shorts.length; i += 2) ...[
          if (i > 0) const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _FactCell(
                  label: shorts[i].$1,
                  value: shorts[i].$2,
                  ink: ink,
                  muted: muted,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: i + 1 < shorts.length
                    ? _FactCell(
                        label: shorts[i + 1].$1,
                        value: shorts[i + 1].$2,
                        ink: ink,
                        muted: muted,
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ],
        for (final row in longs) ...[
          const SizedBox(height: 8),
          _FactCell(label: row.$1, value: row.$2, ink: ink, muted: muted),
        ],
      ],
    );
  }
}

bool _spansRow(String label, String value) {
  final key = label.toLowerCase();
  if (key.contains('address') ||
      key.contains('subject') ||
      key.contains('note')) {
    return true;
  }
  return value.contains('\n') || value.trim().length > 28;
}

class _FactCell extends StatelessWidget {
  const _FactCell({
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
    final shown = _emptyAsNone(value);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: uiTextStyle(fontSize: 11, color: muted),
        ),
        const SizedBox(height: 2),
        Text(
          shown,
          softWrap: true,
          style: uiTextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: shown == 'None' ? _noneInk(context) : ink,
          ),
        ),
      ],
    );
  }
}

Future<double?> _askUsdBdtRate(
  BuildContext context, {
  double? current,
}) {
  final controller = TextEditingController(
    text: current == null ? '' : _trimRate(current),
  );
  return showOpsFormSheet<double>(
    context: context,
    builder: (ctx) => ModuleScope(
      kind: ModuleKind.leave,
      child: _UsdRateForm(controller: controller),
    ),
  ).whenComplete(controller.dispose);
}

class _UsdRateForm extends StatefulWidget {
  const _UsdRateForm({required this.controller});

  final TextEditingController controller;

  @override
  State<_UsdRateForm> createState() => _UsdRateFormState();
}

class _UsdRateFormState extends State<_UsdRateForm> {
  String? _error;

  void _apply() {
    final rate = double.tryParse(widget.controller.text.trim());
    if (rate == null || rate <= 0) {
      setState(() => _error = 'Enter how many BDT equal 1 USD');
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    Navigator.of(context).pop(rate);
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = ModuleCardFace.title(dark);
    final muted = ModuleCardFace.subtitle(dark);
    final bar = ModuleCardFace.face(ModuleKind.leave, dark);
    return Material(
      color: bar,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: 'Close',
                  onPressed: () {
                    FocusManager.instance.primaryFocus?.unfocus();
                    Navigator.of(context).maybePop();
                  },
                  icon: Icon(Icons.close_rounded, color: ink),
                ),
                Expanded(
                  child: Text(
                    'USD to BDT',
                    style: TextStyle(
                      color: ink,
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
              child: Text(
                '1 USD = ? BDT',
                style: TextStyle(color: muted, fontSize: 13),
              ),
            ),
            CRMTextField(
              label: 'Exchange rate',
              hint: '120',
              controller: widget.controller,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _apply(),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.error,
                  fontSize: 12,
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            Row(
              children: [
                Expanded(
                  child: CRMButton(
                    text: 'Cancel',
                    type: CRMButtonType.secondary,
                    isFullWidth: true,
                    onPressed: () {
                      FocusManager.instance.primaryFocus?.unfocus();
                      Navigator.of(context).maybePop();
                    },
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: CRMButton(
                    text: 'Apply',
                    isFullWidth: true,
                    onPressed: _apply,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

String _trimRate(double rate) {
  if (rate == rate.roundToDouble()) return rate.toInt().toString();
  return rate.toString();
}

String _shownMoney(String? raw, double? rate) {
  final text = raw?.trim() ?? '';
  if (text.isEmpty || rate == null || text.contains('%')) return text;
  final number = _parseAmount(text);
  if (number == null) return text;
  return '${AppConstants.currencySymbol}${_formatBdt(number * rate)}';
}

double? _parseAmount(String raw) {
  final cleaned = raw.replaceAll(RegExp(r'[^0-9.\-]'), '');
  if (cleaned.isEmpty || cleaned == '-' || cleaned == '.') return null;
  return double.tryParse(cleaned);
}

String _formatBdt(num value) {
  final negative = value < 0;
  final fixed = value.abs().toStringAsFixed(2);
  final parts = fixed.split('.');
  final whole = parts[0];
  final buf = StringBuffer();
  for (var i = 0; i < whole.length; i++) {
    final remaining = whole.length - i;
    if (i > 0 && remaining % 3 == 0) buf.write(',');
    buf.write(whole[i]);
  }
  final text = '${buf.toString()}.${parts[1]}';
  return negative ? '-$text' : text;
}

class _LineTable extends StatelessWidget {
  const _LineTable({
    required this.document,
    required this.rate,
    required this.onRatePressed,
  });

  final ApprovalDocument document;
  final double? rate;
  final VoidCallback onRatePressed;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = ModuleCardFace.title(dark);
    final muted = ModuleCardFace.subtitle(dark);
    final lineColor = dark
        ? Colors.white.withValues(alpha: 0.08)
        : const Color(0xFFE7E0D6);
    final bill = _usesAmountColumns(document.kind);
    final headers = bill
        ? const [
            'Details',
            'Account',
            'QTY',
            'Rate',
            'VAT',
            'Amount',
          ]
        : const [
            'Vendor',
            'Item',
            'QTY',
            'Unit buying',
            'Unit selling',
            'VAT',
            'Total buying',
            'Total selling',
            'Unit GP',
            'Total GP',
          ];
    final textHeaders = bill
        ? const {'Details', 'Account'}
        : const {'Vendor', 'Item'};

    String valueFor(ApprovalLine line, String header) {
      return switch (header) {
        'Vendor' => line.vendor ?? '',
        'Item' => line.title,
        'Details' => _billDetails(line),
        'Account' => line.account ?? '',
        'QTY' => line.qty ?? '',
        'Unit buying' => _shownMoney(line.buying, rate),
        'Unit selling' => _shownMoney(line.rate, rate),
        'Rate' => _shownMoney(line.rate ?? line.buying, rate),
        'VAT' => _shownMoney(line.vat, rate),
        'Total buying' => _shownMoney(line.totalBuying, rate),
        'Total selling' => _shownMoney(line.amount, rate),
        'Amount' => _shownMoney(line.amount, rate),
        'Unit GP' => _shownMoney(line.unitGp, rate),
        'Total GP' => _shownMoney(line.gp, rate),
        _ => '',
      };
    }

    Widget cell(String text, {required bool header, required bool numeric}) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(10, 8, 14, 8),
        child: Text(
          text.trim(),
          softWrap: false,
          textAlign: numeric ? TextAlign.right : TextAlign.left,
          style: uiTextStyle(
            fontSize: header ? 11 : 13,
            fontWeight: header ? FontWeight.w600 : FontWeight.w500,
            color: header ? muted : ink,
            height: 1.2,
          ),
        ),
      );
    }

    final rateLabel = rate == null
        ? r'$ → ৳'
        : r'$ → ৳ ${_trimRate(rate!)}';
    return CRMCard(
      padding: const EdgeInsets.fromLTRB(12, 10, 4, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 8, bottom: 6),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Item table',
                    style: uiTextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: ink,
                    ),
                  ),
                ),
                if (document.kind == ApprovalKind.quote)
                  CRMButton(
                    text: rateLabel,
                    type: CRMButtonType.secondary,
                    size: CRMButtonSize.small,
                    onPressed: onRatePressed,
                  ),
              ],
            ),
          ),
          SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Table(
          defaultColumnWidth: const IntrinsicColumnWidth(),
          border: TableBorder(
            horizontalInside: BorderSide(color: lineColor),
          ),
          children: [
            TableRow(
              children: [
                for (final header in headers)
                  cell(
                    header,
                    header: true,
                    numeric: !textHeaders.contains(header),
                  ),
              ],
            ),
            for (final line in document.lines)
              TableRow(
                children: [
                  for (final header in headers)
                    cell(
                      valueFor(line, header),
                      header: false,
                      numeric: !textHeaders.contains(header),
                    ),
                ],
              ),
          ],
        ),
          ),
        ],
      ),
    );
  }
}

class _PriceSummary extends StatelessWidget {
  const _PriceSummary({required this.document, required this.rate});

  final ApprovalDocument document;
  final double? rate;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = ModuleCardFace.title(dark);
    final muted = ModuleCardFace.subtitle(dark);
    final rows = _totalRows(document);
    return CRMCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _summaryTitle(document.kind),
            style: uiTextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: ink,
            ),
          ),
          if (rate != null) ...[
            const SizedBox(height: 4),
            Text(
              '1 USD = ${_trimRate(rate!)} BDT',
              style: uiTextStyle(fontSize: 12, color: muted),
            ),
          ],
          const SizedBox(height: 10),
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: Text(
                    rows[i].$1,
                    style: uiTextStyle(
                      fontSize: rows[i].$3 ? 14 : 13,
                      fontWeight: rows[i].$3 ? FontWeight.w600 : FontWeight.w500,
                      color: rows[i].$3 ? ink : muted,
                    ),
                  ),
                ),
                Text(
                  _shownMoney(rows[i].$2, rate),
                  style: uiTextStyle(
                    fontSize: rows[i].$3 ? 16 : 13,
                    fontWeight: FontWeight.w600,
                    color: ink,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _DecisionBar extends StatelessWidget {
  const _DecisionBar({
    required this.acting,
    required this.onReject,
    required this.onApprove,
  });

  final bool acting;
  final VoidCallback? onReject;
  final VoidCallback? onApprove;

  @override
  Widget build(BuildContext context) {
    final error = Theme.of(context).colorScheme.error;
    final bottom = MediaQuery.viewPaddingOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 4, 16, bottom > 0 ? bottom : 8),
      child: Row(
        children: [
          if (acting) ...[
            const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: OutlinedButton(
              onPressed: onReject,
              style: OutlinedButton.styleFrom(
                foregroundColor: error,
                visualDensity: VisualDensity.compact,
              ),
              child: const Text('Reject'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: FilledButton(
              onPressed: onApprove,
              style: FilledButton.styleFrom(
                visualDensity: VisualDensity.compact,
              ),
              child: const Text('Approve'),
            ),
          ),
        ],
      ),
    );
  }
}

class _NotesBlock extends StatelessWidget {
  const _NotesBlock({required this.document});

  final ApprovalDocument document;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = ModuleCardFace.title(dark);
    final muted = ModuleCardFace.subtitle(dark);
    final notes = _noteText(document);
    if (notes.isEmpty) return const SizedBox.shrink();

    return CRMCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Note',
            style: uiTextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: muted,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            notes,
            softWrap: true,
            style: uiTextStyle(fontSize: 13, color: ink, height: 1.4),
          ),
        ],
      ),
    );
  }
}

String _summaryTitle(ApprovalKind kind) {
  return switch (kind) {
    ApprovalKind.quote => 'Quotation summary',
    ApprovalKind.invoice => 'Invoice summary',
    ApprovalKind.bill => 'Bill summary',
    ApprovalKind.purchaseOrder => 'PO summary',
  };
}

List<(String, String, bool)> _totalRows(ApprovalDocument document) {
  final rows = <(String, String, bool)>[];
  void add(String label, String? value, {bool emphasis = false}) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return;
    if (rows.any((row) => row.$1 == label)) return;
    if (label == 'Total selling' &&
        rows.any((row) => row.$1 == 'Subtotal' && row.$2 == text)) {
      return;
    }
    rows.add((label, text, emphasis));
  }

  final zero = approvalZeroMoney(document.currency);
  void addCharge(String name, String? money, String? percent) {
    final value = _chargeValue(money, percent, zero);
    add(_chargeLabel(name, percent, value), value);
  }
  if (_usesAmountColumns(document.kind)) {
    add('Subtotal', document.subtotal);
    addCharge('Discount', document.discount, document.discountPercent);
    addCharge('VAT', document.vatAmount, document.vatPercent);
    add('Total', document.totalCodeLabel, emphasis: true);
    return rows;
  }
  add('Subtotal', document.subtotal);
  add('Total selling', document.totalSelling);
  addCharge('Discount', document.discount, document.discountPercent);
  addCharge('VAT', document.vatAmount, document.vatPercent);
  add('Total', document.totalCodeLabel, emphasis: true);
  add('Total GP', document.totalGp);
  return rows;
}

bool _usesAmountColumns(ApprovalKind kind) {
  return kind == ApprovalKind.bill || kind == ApprovalKind.purchaseOrder;
}

String _chargeValue(String? money, String? percent, String zero) {
  final amount = money?.trim() ?? '';
  final rate = percent?.trim() ?? '';
  final amountNumber =
      amount.isEmpty || amount.contains('%') ? null : _parseAmount(amount);
  final rateNumber = rate.isEmpty ? null : _parseAmount(rate);
  if (amountNumber != null && amountNumber != 0) return amount;
  if (rateNumber != null && rateNumber != 0) return rate;
  if (amount.isNotEmpty && !amount.contains('%')) return amount;
  if (amount.contains('%')) return amount;
  return zero;
}

String _chargeLabel(String name, String? percent, String value) {
  final rate = percent?.trim() ?? '';
  if (rate.isEmpty || value.contains('%')) return name;
  final number = _parseAmount(rate);
  if (number == null || number == 0) return name;
  return '$name ($rate)';
}

String _billDetails(ApprovalLine line) {
  final details = (line.details ?? '').trim();
  if (details.isNotEmpty) return details;
  final title = line.title.trim();
  if (title.isNotEmpty && title != 'Item') return title;
  final note = (line.note ?? '').trim();
  if (note.isNotEmpty) return note;
  for (final cell in line.cells) {
    final key = cell.label.toLowerCase();
    if (key.contains('account') ||
        key.contains('qty') ||
        key.contains('quantity') ||
        key.contains('rate') ||
        key.contains('vat') ||
        key.contains('amount') ||
        key.contains('price') ||
        key.contains('total')) {
      continue;
    }
    final value = cell.value.trim();
    if (value.isEmpty) continue;
    if (RegExp(r'^[\d,.\s%$৳€£$-]+$').hasMatch(value)) continue;
    return value;
  }
  return '';
}

String _noteText(ApprovalDocument document) {
  final notes = (document.notes ?? '').trim();
  final terms = (document.termsBody ?? '').trim();
  if (notes.isEmpty || notes == terms) return '';
  return notes;
}

String _emptyAsNone(String value) {
  final text = value.trim();
  if (text.isEmpty || text == '[]' || text == '{}' || text == 'null') {
    return 'None';
  }
  return text;
}

/// Light mode uses the bright grey from the More page. Dark stays soft.
Color _noneInk(BuildContext context) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  return dark ? AppColors.darkTextTertiary : const Color(0xFFB0A8C4);
}

