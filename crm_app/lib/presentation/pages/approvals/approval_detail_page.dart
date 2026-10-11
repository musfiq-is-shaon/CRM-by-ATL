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
                _SummaryCard(document: shown),
                if (shown.lines.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  _LineList(document: shown),
                ],
                if ((shown.notes ?? '').trim().isNotEmpty ||
                    (shown.termsBody ?? '').trim().isNotEmpty) ...[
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

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.document});

  final ApprovalDocument document;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = ModuleCardFace.title(dark);
    final muted = ModuleCardFace.subtitle(dark);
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
          if (rows.isNotEmpty) ...[
            const SizedBox(height: 10),
            _FactGrid(rows: rows, ink: ink, muted: muted),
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
    if ((document.version ?? '').trim().isNotEmpty)
      ('Version', document.version!.trim()),
    if ((document.currency ?? '').trim().isNotEmpty)
      ('Currency', document.currency!.trim()),
    if (prospect.isNotEmpty && prospect != party) ('Prospect', prospect),
    if ((document.subject ?? '').trim().isNotEmpty)
      ('Subject', document.subject!.trim()),
    if ((document.address ?? '').trim().isNotEmpty)
      ('Address', document.address!.trim()),
    for (final fact in document.facts) (fact.label, fact.value),
  ];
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

const _indexCol = 18.0;
const _qtyCol = 48.0;
const _amountCol = 96.0;

class _LineList extends StatelessWidget {
  const _LineList({required this.document});

  final ApprovalDocument document;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = ModuleCardFace.title(dark);
    final muted = ModuleCardFace.subtitle(dark);
    final lineColor = dark
        ? Colors.white.withValues(alpha: 0.08)
        : const Color(0xFFE7E0D6);
    final lines = document.lines;
    final totals = _totalRows(document);
    final quote = document.kind == ApprovalKind.quote;
    final showQty = lines.any((line) => (line.qty ?? '').trim().isNotEmpty);
    final showAmount =
        lines.any((line) => (line.amount ?? '').trim().isNotEmpty) ||
        totals.isNotEmpty;

    return CRMCard(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _LineHeader(
            showQty: showQty,
            showAmount: showAmount,
            muted: muted,
          ),
          Divider(height: 12, thickness: 1, color: lineColor),
          for (var i = 0; i < lines.length; i++) ...[
            if (i > 0) Divider(height: 12, thickness: 1, color: lineColor),
            _LineRow(
              index: i + 1,
              line: lines[i],
              quote: quote,
              showQty: showQty,
              showAmount: showAmount,
              ink: ink,
              muted: muted,
            ),
          ],
          if (totals.isNotEmpty) ...[
            Divider(height: 12, thickness: 1, color: lineColor),
            for (final row in totals)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        row.$1,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.right,
                        style: uiTextStyle(
                          fontSize: 12,
                          fontWeight:
                              row.$3 ? FontWeight.w600 : FontWeight.w500,
                          color: row.$3 ? ink : muted,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: _amountCol,
                      child: Text(
                        row.$2,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.right,
                        style: uiTextStyle(
                          fontSize: row.$3 ? 13 : 12,
                          fontWeight: FontWeight.w600,
                          color: ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _LineHeader extends StatelessWidget {
  const _LineHeader({
    required this.showQty,
    required this.showAmount,
    required this.muted,
  });

  final bool showQty;
  final bool showAmount;
  final Color muted;

  @override
  Widget build(BuildContext context) {
    final style = uiTextStyle(
      fontSize: 10,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.4,
      color: muted,
    );
    return Row(
      children: [
        const SizedBox(width: _indexCol),
        Expanded(child: Text('Item', maxLines: 1, style: style)),
        if (showQty)
          SizedBox(
            width: _qtyCol,
            child: Text(
              'Qty',
              maxLines: 1,
              textAlign: TextAlign.right,
              style: style,
            ),
          ),
        if (showAmount)
          SizedBox(
            width: _amountCol,
            child: Text(
              'Amount',
              maxLines: 1,
              textAlign: TextAlign.right,
              style: style,
            ),
          ),
      ],
    );
  }
}

class _LineRow extends StatelessWidget {
  const _LineRow({
    required this.index,
    required this.line,
    required this.quote,
    required this.showQty,
    required this.showAmount,
    required this.ink,
    required this.muted,
  });

  final int index;
  final ApprovalLine line;
  final bool quote;
  final bool showQty;
  final bool showAmount;
  final Color ink;
  final Color muted;

  @override
  Widget build(BuildContext context) {
    final title = line.title.trim().isEmpty ? 'None' : line.title.trim();
    final qty = (line.qty ?? '').trim();
    final amount = (line.amount ?? '').trim();
    final who = [
      if ((line.vendor ?? '').trim().isNotEmpty) line.vendor!.trim(),
      if ((line.account ?? '').trim().isNotEmpty) line.account!.trim(),
    ].join(' · ');
    final facts = _lineFacts(line, quote);
    final extra = (line.extra ?? '').trim();
    final note = (line.note ?? '').trim();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            SizedBox(
              width: _indexCol,
              child: Text(
                '$index',
                maxLines: 1,
                style: uiTextStyle(fontSize: 11, color: muted),
              ),
            ),
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: uiTextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: title == 'None' ? _noneInk(context) : ink,
                ),
              ),
            ),
            if (showQty)
              SizedBox(
                width: _qtyCol,
                child: Text(
                  qty,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  style: uiTextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: ink,
                  ),
                ),
              ),
            if (showAmount)
              SizedBox(
                width: _amountCol,
                child: Text(
                  amount,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  style: uiTextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: ink,
                  ),
                ),
              ),
          ],
        ),
        if (facts.isNotEmpty) _Subline(text: facts, muted: muted),
        if (who.isNotEmpty) _Subline(text: who, muted: muted),
        if (extra.isNotEmpty) _Subline(text: extra, muted: muted),
        if (note.isNotEmpty) _Subline(text: note, muted: muted),
      ],
    );
  }
}

class _Subline extends StatelessWidget {
  const _Subline({required this.text, required this.muted});

  final String text;
  final Color muted;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: _indexCol, top: 2),
      child: Text(
        text,
        softWrap: true,
        style: uiTextStyle(fontSize: 11, color: muted, height: 1.35),
      ),
    );
  }
}

String _lineFacts(ApprovalLine line, bool quote) {
  String? text(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return null;
    return trimmed;
  }

  return [
    if (text(line.buying) != null) 'Buy ${text(line.buying)}',
    if (text(line.rate) != null)
      '${quote ? 'Sell' : 'Rate'} ${text(line.rate)}',
    if (text(line.vat) != null) 'VAT ${text(line.vat)}',
    if (text(line.gp) != null) 'GP ${text(line.gp)}',
  ].join(' · ');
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
