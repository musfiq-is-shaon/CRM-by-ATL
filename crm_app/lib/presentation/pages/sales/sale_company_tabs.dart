import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_page_transitions.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/design_tokens.dart';
import '../../../data/models/approval_document.dart';
import '../../../data/models/task_model.dart';
import '../../providers/sale_provider.dart';
import '../../widgets/crm_card.dart';
import '../../widgets/loading_widget.dart';
import '../../widgets/ops/ops.dart';
import '../../widgets/status_badge.dart';
import '../tasks/task_detail_page.dart';

/// Company tasks, deals, and quotes, plus this deal's activity.
class SaleCompanyTabs extends ConsumerWidget {
  const SaleCompanyTabs({
    super.key,
    required this.saleId,
    required this.companyId,
    required this.companyName,
    required this.activity,
    required this.onOpenDeal,
  });

  final String saleId;
  final String? companyId;
  final String companyName;
  final Widget activity;
  final ValueChanged<String> onOpenDeal;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final mark = ModuleCardFace.mark(ModuleKind.sales, dark);
    final linked = companyId != null && companyId!.isNotEmpty;
    final taskCount = linked
        ? _tabCount(ref.watch(companyTasksProvider(companyId!)))
        : '';
    final dealCount = linked
        ? _tabCount(ref.watch(companyDealsProvider(companyId!)))
        : '';
    final quoteCount = linked
        ? _tabCount(
            ref.watch(
              companyQuotesProvider((id: companyId!, name: companyName)),
            ),
          )
        : '';
    final activityCount = _tabCount(ref.watch(saleActivitiesProvider(saleId)));

    return DefaultTabController(
      length: 4,
      child: Column(
        children: [
          TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            labelColor: mark,
            unselectedLabelColor: ModuleCardFace.subtitle(dark),
            indicatorColor: mark,
            indicatorWeight: 2.5,
            labelStyle: uiTextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            unselectedLabelStyle: uiTextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
            tabs: [
              Tab(text: 'Tasks$taskCount'),
              Tab(text: 'Deals$dealCount'),
              Tab(text: 'Activity$activityCount'),
              Tab(text: 'Quotes$quoteCount'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                _CompanyTasks(companyId: companyId),
                _CompanyDeals(
                  companyId: companyId,
                  currentSaleId: saleId,
                  onOpenDeal: onOpenDeal,
                ),
                ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                  children: [activity],
                ),
                _CompanyQuotes(companyId: companyId, companyName: companyName),
              ],
            ),
          ),
        ],
      ),
    );
  }

}

String _tabCount<T>(AsyncValue<List<T>> async) {
  return async.maybeWhen(
    data: (items) => ' ${items.length}',
    orElse: () => '',
  );
}

class _CompanyTasks extends ConsumerWidget {
  const _CompanyTasks({required this.companyId});

  final String? companyId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (companyId == null || companyId!.isEmpty) {
      return const _TabNote(
        title: 'No company',
        subtitle: 'Link a company to see its tasks.',
      );
    }
    final async = ref.watch(companyTasksProvider(companyId!));
    return async.when(
      loading: () => const ListSkeletonLoader(itemCount: 4),
      error: (error, stack) => const _TabNote(
        title: 'Tasks unavailable',
        subtitle: 'Pull back and open the deal again.',
      ),
      data: (tasks) {
        if (tasks.isEmpty) {
          return const _TabNote(
            title: 'No tasks',
            subtitle: 'This company has no tasks yet.',
          );
        }
        final sorted = [...tasks]..sort(_byDue);
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          itemCount: sorted.length,
          itemBuilder: (context, index) {
            final task = sorted[index];
            final assignee = task.assignToUser?.name;
            final due = task.dueDatetime == null
                ? null
                : _shortDate(task.dueDatetime!);
            final subtitle = [
              if (assignee != null && assignee.isNotEmpty) assignee,
              ?due,
            ].join(' · ');
            final pending = task.status == 'pending';
            final finished =
                task.status == 'completed' || task.status == 'cancelled';
            final dark = Theme.of(context).brightness == Brightness.dark;
            return OpsListCard(
              title: task.title.isEmpty ? 'Task' : task.title,
              titleColor: pending
                  ? StatusInk.foreground(dark, StatusTone.bad)
                  : TaskCardInk.title(dark),
              strikeTitle: finished,
              subtitle: subtitle.isEmpty ? null : subtitle,
              subtitleColor: TaskCardInk.meta(dark),
              leading: OpsListCard.iconChip(
                context,
                icon: Icons.task_alt_rounded,
              ),
              trailing: StatusBadge(
                status: task.status,
                type: 'task',
                compact: true,
              ),
              onTap: () {
                Navigator.push(
                  context,
                  AppPageRoute(
                    builder: (_) => TaskDetailPage(taskId: task.id),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }
}

class _CompanyDeals extends ConsumerWidget {
  const _CompanyDeals({
    required this.companyId,
    required this.currentSaleId,
    required this.onOpenDeal,
  });

  final String? companyId;
  final String currentSaleId;
  final ValueChanged<String> onOpenDeal;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (companyId == null || companyId!.isEmpty) {
      return const _TabNote(
        title: 'No company',
        subtitle: 'Link a company to see its deals.',
      );
    }
    final async = ref.watch(companyDealsProvider(companyId!));
    return async.when(
      loading: () => const ListSkeletonLoader(itemCount: 4),
      error: (error, stack) => const _TabNote(
        title: 'Deals unavailable',
        subtitle: 'Pull back and open the deal again.',
      ),
      data: (deals) {
        if (deals.isEmpty) {
          return const _TabNote(
            title: 'No deals',
            subtitle: 'This company has no deals yet.',
          );
        }
        final sorted = [...deals]..sort((a, b) {
            if (a.id == currentSaleId) return -1;
            if (b.id == currentSaleId) return 1;
            return 0;
          });
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          itemCount: sorted.length,
          itemBuilder: (context, index) {
            final sale = sorted[index];
            final here = sale.id == currentSaleId;
            final close = sale.expectedClosingDate == null
                ? null
                : _shortDate(sale.expectedClosingDate!);
            final subtitle = [
              if (here) 'This deal',
              ?close,
            ].join(' · ');
            return OpsListCard(
              title: sale.prospect.isEmpty ? 'Deal' : sale.prospect,
              subtitle: subtitle.isEmpty ? null : subtitle,
              showChevron: !here,
              leading: OpsListCard.iconChip(
                context,
                icon: Icons.trending_up_rounded,
                color: ModuleCardFace.mark(
                  ModuleKind.sales,
                  Theme.of(context).brightness == Brightness.dark,
                ),
              ),
              trailing: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    sale.formattedRevenue,
                    style: uiTextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: ModuleCardFace.title(
                        Theme.of(context).brightness == Brightness.dark,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  StatusBadge(status: sale.status, type: 'sale', compact: true),
                ],
              ),
              onTap: here ? null : () => onOpenDeal(sale.id),
            );
          },
        );
      },
    );
  }
}

class _CompanyQuotes extends ConsumerWidget {
  const _CompanyQuotes({
    required this.companyId,
    required this.companyName,
  });

  final String? companyId;
  final String companyName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (companyId == null || companyId!.isEmpty) {
      return const _TabNote(
        title: 'No company',
        subtitle: 'Link a company to see its quotes.',
      );
    }
    final async = ref.watch(
      companyQuotesProvider((id: companyId!, name: companyName)),
    );
    return async.when(
      loading: () => const ListSkeletonLoader(itemCount: 3),
      error: (error, stack) => const _TabNote(
        title: 'Quotes unavailable',
        subtitle: 'Pull back and open the deal again.',
      ),
      data: (quotes) {
        if (quotes.isEmpty) {
          return const _TabNote(
            title: 'No quotes',
            subtitle: 'This company has no quotes yet.',
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          itemCount: quotes.length,
          itemBuilder: (context, index) => _quoteCard(context, quotes[index]),
        );
      },
    );
  }

  Widget _quoteCard(BuildContext context, ApprovalDocument quote) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final subtitle = [
      if (quote.status.isNotEmpty) quote.statusLabel,
      if (quote.dateLabel != null && quote.dateLabel!.isNotEmpty)
        quote.dateLabel!,
    ].join(' · ');
    return OpsListCard(
      title: quote.number.isEmpty ? 'Quote' : quote.number,
      subtitle: subtitle.isEmpty ? null : subtitle,
      showChevron: false,
      leading: OpsListCard.iconChip(
        context,
        icon: Icons.request_quote_outlined,
      ),
      trailing: quote.amount == null || quote.amount!.isEmpty
          ? null
          : Text(
              quote.amount!,
              style: uiTextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: ModuleCardFace.title(dark),
              ),
            ),
    );
  }
}

class _TabNote extends StatelessWidget {
  const _TabNote({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              style: uiTextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: ModuleCardFace.title(dark),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: uiTextStyle(
                fontSize: 13,
                color: ModuleCardFace.subtitle(dark),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

int _byDue(Task a, Task b) {
  final left = a.dueDatetime;
  final right = b.dueDatetime;
  if (left == null && right == null) return 0;
  if (left == null) return 1;
  if (right == null) return -1;
  return left.compareTo(right);
}

String _shortDate(DateTime date) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  final year = (date.year % 100).toString().padLeft(2, '0');
  return '${date.day} ${months[date.month - 1]} $year';
}
