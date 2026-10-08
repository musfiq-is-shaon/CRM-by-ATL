import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/approval_document.dart';
import '../../providers/approvals_provider.dart';
import '../../widgets/app_semantic_pill.dart';
import '../../widgets/crm_card.dart';
import '../../widgets/ops/ops.dart';
import 'approval_actions.dart';

class ApprovalDetailPage extends ConsumerWidget {
  const ApprovalDetailPage({super.key, required this.document});

  final ApprovalDocument document;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
    final number = shown.number.isNotEmpty ? shown.number : shown.id;
    final muted = ModuleCardFace.subtitle(dark);

    return OpsModuleScaffold(
      atmosphere: ModuleKind.leave,
      title: number,
      subtitle: shown.kind.label,
      heroLeading: IconButton(
        tooltip: 'Back',
        icon: Icon(Icons.arrow_back, color: onHero),
        onPressed: () => Navigator.pop(context),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          if (detail.isLoading)
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: LinearProgressIndicator(minHeight: 2),
            ),
          _SummaryCard(document: shown),
          if (shown.lines.isNotEmpty) ...[
            const SizedBox(height: 12),
            _LineTable(document: shown),
          ],
          if ((shown.notes ?? '').trim().isNotEmpty ||
              (shown.termsBody ?? '').trim().isNotEmpty) ...[
            const SizedBox(height: 12),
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
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (acting)
                const Padding(
                  padding: EdgeInsets.only(right: 8),
                  child: SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
              TextButton(
                onPressed: acting
                    ? null
                    : () async {
                        final done = await rejectApprovalDocument(
                          context,
                          ref,
                          document,
                        );
                        if (done && context.mounted) Navigator.pop(context);
                      },
                style: TextButton.styleFrom(
                  foregroundColor: Theme.of(context).colorScheme.error,
                ),
                child: const Text('Reject'),
              ),
              TextButton(
                onPressed: acting
                    ? null
                    : () async {
                        final done = await approveApprovalDocument(
                          context,
                          ref,
                          document,
                        );
                        if (done && context.mounted) Navigator.pop(context);
                      },
                child: const Text('Approve'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.document});

  final ApprovalDocument document;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = ModuleCardFace.title(dark);
    final muted = ModuleCardFace.subtitle(dark);
    final party = (document.party ?? '').trim();
    final rows = _summaryRows(document);

    return CRMCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AppSemanticPill(
                label: document.statusLabel,
                tone: _approvalTone(document.status),
              ),
              const Spacer(),
              if (document.amountLabel != null)
                Text(
                  document.amountLabel!,
                  style: uiTextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: ink,
                  ),
                ),
            ],
          ),
          if (party.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              party,
              style: uiTextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: ink,
              ),
            ),
          ],
          if (rows.isNotEmpty) ...[
            const SizedBox(height: 10),
            for (var i = 0; i < rows.length; i++) ...[
              if (i > 0) const SizedBox(height: 6),
              _FactRow(label: rows[i].$1, value: rows[i].$2, ink: ink, muted: muted),
            ],
          ],
        ],
      ),
    );
  }
}

List<(String, String)> _summaryRows(ApprovalDocument document) {
  final personLabel = document.kind == ApprovalKind.quote ? 'KAM' : 'Sales person';
  final prospect = (document.prospect ?? '').trim();
  final party = (document.party ?? '').trim();
  return [
    if ((document.dateLabel ?? '').trim().isNotEmpty)
      ('Date', document.dateLabel!.trim()),
    if ((document.dueLabel ?? '').trim().isNotEmpty)
      ('Due', document.dueLabel!.trim()),
    if ((document.terms ?? '').trim().isNotEmpty)
      ('Terms', document.terms!.trim()),
    if ((document.salesperson ?? '').trim().isNotEmpty)
      (personLabel, document.salesperson!.trim()),
    if (prospect.isNotEmpty && prospect != party) ('Prospect', prospect),
    if ((document.subject ?? '').trim().isNotEmpty)
      ('Subject', document.subject!.trim()),
    if ((document.address ?? '').trim().isNotEmpty)
      ('Address', document.address!.trim()),
    for (final fact in document.facts) (fact.label, fact.value),
  ];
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
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 96,
          child: Text(label, style: uiTextStyle(fontSize: 12, color: muted)),
        ),
        Expanded(
          child: Text(
            _emptyAsNone(value),
            style: uiTextStyle(
              fontSize: 13,
              color: _emptyAsNone(value) == 'None' ? _noneInk(context) : ink,
            ),
          ),
        ),
      ],
    );
  }
}

class _LineColumn {
  const _LineColumn({
    required this.label,
    required this.width,
    required this.numeric,
    required this.cell,
  });

  final String label;
  final double width;
  final bool numeric;
  final String Function(ApprovalLine line, int index) cell;
}

class _LineTable extends StatelessWidget {
  const _LineTable({required this.document});

  final ApprovalDocument document;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = ModuleCardFace.title(dark);
    final muted = ModuleCardFace.subtitle(dark);
    final lineColor = dark
        ? Colors.white.withValues(alpha: 0.08)
        : const Color(0xFFE7E0D6);
    final headerFill = dark
        ? Colors.white.withValues(alpha: 0.05)
        : const Color(0xFFF6F1E8);
    final columns = _columns(document);
    final lines = document.lines;

    final totals = _totalRows(document);

    return CRMCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Table(
            border: TableBorder(
              horizontalInside: BorderSide(color: lineColor),
              bottom: BorderSide(color: lineColor),
            ),
            defaultVerticalAlignment: TableCellVerticalAlignment.middle,
            columnWidths: {
              for (var i = 0; i < columns.length; i++)
                i: FlexColumnWidth(columns[i].width),
            },
            children: [
              TableRow(
                decoration: BoxDecoration(color: headerFill),
                children: [
                  for (final column in columns)
                    _cell(
                      context,
                      column.label,
                      numeric: column.numeric,
                      style: uiTextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: muted,
                      ),
                    ),
                ],
              ),
              for (var i = 0; i < lines.length; i++)
                TableRow(
                  children: [
                    for (final column in columns)
                      _cell(
                        context,
                        column.cell(lines[i], i + 1),
                        numeric: column.numeric,
                        style: uiTextStyle(fontSize: 12, color: ink),
                        note: column.label == 'Item' ||
                                column.label == 'Details'
                            ? lines[i].note
                            : null,
                        noteColor: muted,
                      ),
                  ],
                ),
            ],
          ),
          if (totals.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
              child: Column(
                children: [
                  for (final row in totals)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        children: [
                          const Spacer(),
                          SizedBox(
                            width: 88,
                            child: Text(
                              row.$1,
                              style: uiTextStyle(
                                fontSize: 12,
                                fontWeight: row.$3
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                                color: row.$3 ? ink : muted,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 110,
                            child: Text(
                              row.$2,
                              textAlign: TextAlign.right,
                              style: uiTextStyle(
                                fontSize: row.$3 ? 14 : 13,
                                fontWeight: row.$3
                                    ? FontWeight.w600
                                    : FontWeight.w500,
                                color: ink,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _cell(
    BuildContext context,
    String text, {
    required bool numeric,
    required TextStyle? style,
    String? note,
    Color? noteColor,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      child: Column(
        crossAxisAlignment:
            numeric ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Text(
            _emptyAsNone(text),
            softWrap: true,
            textAlign: numeric ? TextAlign.right : TextAlign.left,
            style: _emptyAsNone(text) == 'None'
                ? style?.copyWith(color: _noneInk(context))
                : style,
          ),
          if ((note ?? '').trim().isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              note!.trim(),
              style: uiTextStyle(fontSize: 11, color: noteColor, height: 1.3),
            ),
          ],
        ],
      ),
    );
  }
}

List<_LineColumn> _columns(ApprovalDocument document) {
  final lines = document.lines;
  final quote = document.kind == ApprovalKind.quote;
  final purchase = document.kind == ApprovalKind.purchaseOrder;
  bool any(String? Function(ApprovalLine line) pick) {
    return lines.any((line) => (pick(line) ?? '').trim().isNotEmpty);
  }

  return [
    _LineColumn(
      label: '#',
      width: 36,
      numeric: true,
      cell: (_, index) => '$index',
    ),
    if (any((line) => line.vendor))
      _LineColumn(
        label: 'Vendor',
        width: 128,
        numeric: false,
        cell: (line, _) => line.vendor ?? '',
      ),
    _LineColumn(
      label: purchase ? 'Details' : 'Item',
      width: 156,
      numeric: false,
      cell: (line, _) => line.title,
    ),
    if (any((line) => line.account))
      _LineColumn(
        label: 'Account',
        width: 148,
        numeric: false,
        cell: (line, _) => line.account ?? '',
      ),
    if (any((line) => line.qty))
      _LineColumn(
        label: 'Qty',
        width: 56,
        numeric: true,
        cell: (line, _) => line.qty ?? '',
      ),
    if (any((line) => line.buying))
      _LineColumn(
        label: 'Buying',
        width: 88,
        numeric: true,
        cell: (line, _) => line.buying ?? '',
      ),
    if (any((line) => line.rate))
      _LineColumn(
        label: quote ? 'Selling' : 'Rate',
        width: 88,
        numeric: true,
        cell: (line, _) => line.rate ?? '',
      ),
    if (any((line) => line.vat))
      _LineColumn(
        label: 'VAT',
        width: 52,
        numeric: true,
        cell: (line, _) => line.vat ?? '',
      ),
    if (any((line) => line.gp))
      _LineColumn(
        label: 'GP',
        width: 80,
        numeric: true,
        cell: (line, _) => line.gp ?? '',
      ),
    if (any((line) => line.amount))
      _LineColumn(
        label: 'Amount',
        width: 96,
        numeric: true,
        cell: (line, _) => line.amount ?? '',
      ),
  ];
}

class _NotesBlock extends StatelessWidget {
  const _NotesBlock({required this.document});

  final ApprovalDocument document;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = ModuleCardFace.title(dark);
    final muted = ModuleCardFace.subtitle(dark);
    final terms = (document.termsBody ?? '').trim();
    var notes = (document.notes ?? '').trim();
    if (notes.isNotEmpty && notes == terms) notes = '';

    return CRMCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (terms.isNotEmpty) ...[
            Text(
              'Terms',
              style: uiTextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: muted,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              terms,
              softWrap: true,
              style: uiTextStyle(fontSize: 13, color: ink, height: 1.4),
            ),
          ],
          if (notes.isNotEmpty) ...[
            if (terms.isNotEmpty) const SizedBox(height: 12),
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
        ],
      ),
    );
  }
}

List<(String, String, bool)> _totalRows(ApprovalDocument document) {
  final vatLabel =
      document.vatPercent == null ? 'VAT' : 'VAT (${document.vatPercent})';
  final rows = <(String, String, bool)>[
    if (document.subtotal != null) ('Subtotal', document.subtotal!, false),
    if (document.discount != null) ('Discount', document.discount!, false),
    if (document.vatAmount != null) (vatLabel, document.vatAmount!, false),
    if (document.totalCodeLabel != null)
      ('Total', document.totalCodeLabel!, true),
    if (document.totalGp != null)
      ('GP', approvalMoneyCode(document.currency, document.totalGp!), false),
  ];
  if (rows.length <= 1) return const [];
  return rows;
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

AppSemanticTone _approvalTone(String status) {
  final key = status.trim().toLowerCase().replaceAll(RegExp(r'[\s-]+'), '_');
  if (key.contains('approv') || key == 'accepted' || key == 'paid') {
    return AppSemanticTone.success;
  }
  if (key.contains('reject') ||
      key.contains('cancel') ||
      key.contains('declin')) {
    return AppSemanticTone.danger;
  }
  if (key.contains('pending') || key == 'submitted' || key == 'draft') {
    return AppSemanticTone.warning;
  }
  return AppSemanticTone.info;
}
