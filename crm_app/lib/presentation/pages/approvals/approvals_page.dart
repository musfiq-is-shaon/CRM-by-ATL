import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_page_transitions.dart';
import '../../../data/models/approval_document.dart';
import '../../providers/approvals_provider.dart';
import '../../widgets/app_semantic_pill.dart';
import '../../widgets/crm_card.dart';
import '../../widgets/loading_widget.dart';
import '../../widgets/ops/ops.dart';
import 'approval_actions.dart';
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
      subtitle: 'Quotes, invoices, bills, and purchase orders',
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
              Tab(text: 'Quotes'),
              Tab(text: 'Invoices'),
              Tab(text: 'Bills'),
              Tab(text: 'Purchase orders'),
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

class _ApprovalCard extends ConsumerWidget {
  const _ApprovalCard({required this.document});

  final ApprovalDocument document;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final title = ModuleCardFace.title(dark);
    final subtitle = ModuleCardFace.subtitle(dark);
    final acting = ref.watch(approvalsProvider).actingId == document.id;
    final number = document.number.isNotEmpty ? document.number : document.id;
    final amountText = document.amount == null || document.amount!.trim().isEmpty
        ? null
        : '${AppConstants.currencySymbol} ${document.amount}';
    final party = document.party?.trim() ?? '';
    final date = document.dateLabel?.trim() ?? '';
    final meta = [
      if (party.isNotEmpty) party,
      if (date.isNotEmpty) date,
    ].join(' · ');

    return CRMCard(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 2),
      backgroundColor: dark ? null : const Color(0xFFD7F3E4),
      onTap: () {
        Navigator.push(
          context,
          AppPageRoute(
            builder: (_) => ApprovalDetailPage(document: document),
          ),
        );
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  number,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: title,
                    fontSize: 15,
                    height: 1.15,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
              if (amountText != null) ...[
                const SizedBox(width: 8),
                Text(
                  amountText,
                  style: TextStyle(
                    color: ModuleCardFace.mark(ModuleKind.leave, dark),
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    height: 1.1,
                  ),
                ),
              ],
              const SizedBox(width: 6),
              AppSemanticPill(
                label: document.statusLabel,
                tone: AppSemanticTone.warning,
              ),
              Icon(Icons.chevron_right_rounded, color: subtitle, size: 20),
            ],
          ),
          if (meta.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              meta,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: subtitle, fontSize: 12),
            ),
          ],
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
                    : () => rejectApprovalDocument(context, ref, document),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  foregroundColor: Theme.of(context).colorScheme.error,
                ),
                child: const Text('Reject'),
              ),
              TextButton(
                onPressed: acting
                    ? null
                    : () => approveApprovalDocument(context, ref, document),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
                child: const Text('Approve'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
