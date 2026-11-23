import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_page_transitions.dart';
import '../../../data/models/approval_document.dart';
import '../../providers/approvals_provider.dart';
import '../../widgets/crm_card.dart';
import '../../widgets/loading_widget.dart';
import '../../widgets/ops/ops.dart';
import '../../widgets/status_badge.dart';
import 'approval_detail_page.dart';

class ApprovalsPage extends ConsumerStatefulWidget {
  const ApprovalsPage({super.key});

  @override
  ConsumerState<ApprovalsPage> createState() => _ApprovalsPageState();
}

class _ApprovalsPageState extends ConsumerState<ApprovalsPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tab;

  static const _kinds = [
    ApprovalKind.quote,
    ApprovalKind.invoice,
    ApprovalKind.bill,
    ApprovalKind.purchaseOrder,
  ];

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: _kinds.length, vsync: this);
    _tab.addListener(_onTab);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(approvalsProvider.notifier).load(ApprovalKind.quote);
    });
  }

  void _onTab() {
    if (_tab.indexIsChanging) return;
    final kind = _kinds[_tab.index];
    final state = ref.read(approvalsProvider);
    if (!state.loaded.contains(kind) && !state.isLoading(kind)) {
      ref.read(approvalsProvider.notifier).load(kind);
    }
  }

  @override
  void dispose() {
    _tab.removeListener(_onTab);
    _tab.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tabInk = ModuleAtmosphere.pageInk(
      ModuleKind.leave,
      Theme.of(context).brightness,
    );

    ref.listen<ApprovalsState>(approvalsProvider, (prev, next) {
      final message = next.error;
      if (message == null || message == prev?.error || !context.mounted) {
        return;
      }
      final kind = next.errorKind;
      if (kind == null) return;
      final hasCached = next.listFor(kind).isNotEmpty;
      if (!hasCached) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
      ref.read(approvalsProvider.notifier).clearError();
    });

    return OpsModuleScaffold(
      atmosphere: ModuleKind.leave,
      title: 'Approvals',
      subtitle: 'Quote, invoice, bill, and PO',
      body: Column(
        children: [
          TabBar(
            controller: _tab,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            labelColor: tabInk,
            unselectedLabelColor: tabInk.withValues(alpha: 0.58),
            indicatorColor: tabInk,
            indicatorSize: TabBarIndicatorSize.label,
            dividerColor: Colors.transparent,
            tabs: const [
              Tab(text: 'Quote'),
              Tab(text: 'Invoice'),
              Tab(text: 'Bill'),
              Tab(text: 'PO'),
            ],
          ),
          Expanded(
            child: TabBarView(
              controller: _tab,
              children: [
                for (final kind in _kinds) _ApprovalTab(kind: kind),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ApprovalTab extends ConsumerWidget {
  const _ApprovalTab({required this.kind});

  final ApprovalKind kind;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(approvalsProvider);
    final items = state.listFor(kind);
    final loading = state.isLoading(kind) && items.isEmpty;
    final failed = state.errorKind == kind &&
        state.error != null &&
        items.isEmpty &&
        state.loaded.contains(kind);

    if (loading) {
      return const LoadingWidget();
    }
    if (failed) {
      return OpsEmptyState(
        title: 'Could not load approvals',
        subtitle: state.error!,
        icon: Icons.error_outline,
        buttonText: 'Retry',
        onButtonPressed: () => ref.read(approvalsProvider.notifier).load(kind),
      );
    }

    return RefreshIndicator(
      onRefresh: () => ref.read(approvalsProvider.notifier).load(kind),
      child: items.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: const [
                SizedBox(height: 80),
                OpsEmptyState(
                  title: 'Nothing waiting',
                  subtitle: 'Pending documents will show up here.',
                  icon: Icons.fact_check_outlined,
                ),
              ],
            )
          : ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              itemCount: items.length,
              itemBuilder: (context, index) {
                return _ApprovalCard(document: items[index]);
              },
            ),
    );
  }
}

class _ApprovalCard extends StatelessWidget {
  const _ApprovalCard({required this.document});

  final ApprovalDocument document;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final subject = document.kind == ApprovalKind.quote
        ? ''
        : (document.subject ?? '').trim();
    final date = (document.dateLabel ?? '').trim();
    final code = document.codeLabel.trim();
    final amount = (document.amountLabel ?? '').trim();
    final createdBy = _createdBy(document);
    final vendor = document.kind == ApprovalKind.bill ||
            document.kind == ApprovalKind.purchaseOrder
        ? (document.vendor ?? '').trim()
        : '';
    final due = document.kind == ApprovalKind.invoice ||
            document.kind == ApprovalKind.purchaseOrder
        ? (document.dueLabel ?? '').trim()
        : '';

    return OpsListCard(
      title: document.headline,
      leading: OpsListCard.iconChip(
        context,
        icon: Icons.fact_check_outlined,
        color: Theme.of(context).colorScheme.primary,
      ),
      trailing: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          StatusBadge(
            status: document.statusLabel,
            type: 'approval',
            compact: true,
          ),
          if (amount.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              amount,
              textAlign: TextAlign.right,
              style: TextStyle(
                color: ModuleCardFace.title(dark),
                fontSize: 13,
                height: 1.2,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ],
      ),
      detail: _ApprovalCardFacts(
        subject: subject,
        vendor: vendor,
        due: due,
        date: date,
        code: code,
        createdBy: createdBy,
        body: ModuleCardFace.title(dark),
        muted: ModuleCardFace.subtitle(dark),
      ),
      onTap: () {
        Navigator.push(
          context,
          AppPageRoute(
            builder: (_) => ApprovalDetailPage(document: document),
          ),
        );
      },
    );
  }
}

String _createdBy(ApprovalDocument document) {
  for (final fact in document.facts) {
    if (fact.label == 'Created by' && fact.value.trim().isNotEmpty) {
      return fact.value.trim();
    }
  }
  return '';
}

class _ApprovalCardFacts extends StatelessWidget {
  const _ApprovalCardFacts({
    required this.subject,
    required this.vendor,
    required this.due,
    required this.date,
    required this.code,
    required this.createdBy,
    required this.body,
    required this.muted,
  });

  final String subject;
  final String vendor;
  final String due;
  final String date;
  final String code;
  final String createdBy;
  final Color body;
  final Color muted;

  @override
  Widget build(BuildContext context) {
    if (subject.isEmpty &&
        vendor.isEmpty &&
        due.isEmpty &&
        date.isEmpty &&
        code.isEmpty &&
        createdBy.isEmpty) {
      return const SizedBox.shrink();
    }
    final labelStyle = TextStyle(
      color: muted,
      fontSize: 11,
      height: 1.2,
      fontWeight: FontWeight.w500,
    );
    final valueStyle = TextStyle(
      color: muted,
      fontSize: 12,
      height: 1.2,
      fontWeight: FontWeight.w500,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (subject.isNotEmpty)
          Text(
            subject,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: body,
              fontSize: 12,
              height: 1.2,
              fontWeight: FontWeight.w600,
            ),
          ),
        if (vendor.isNotEmpty) _fact('Vendor', vendor, labelStyle, valueStyle),
        if (date.isNotEmpty) _fact('Date', date, labelStyle, valueStyle),
        if (due.isNotEmpty) _fact('Due', due, labelStyle, valueStyle),
        if (createdBy.isNotEmpty) _fact('By', createdBy, labelStyle, valueStyle),
        if (code.isNotEmpty) _fact('No.', code, labelStyle, valueStyle),
      ],
    );
  }

  Widget _fact(
    String label,
    String value,
    TextStyle labelStyle,
    TextStyle valueStyle,
  ) {
    return Padding(
      padding: const EdgeInsets.only(top: 3),
      child: Row(
        children: [
          SizedBox(width: 56, child: Text(label, style: labelStyle)),
          Expanded(
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: valueStyle,
            ),
          ),
        ],
      ),
    );
  }
}
