import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../../core/theme/design_tokens.dart';
import '../../providers/notifications_provider.dart';
import '../../widgets/crm_card.dart';
import '../../widgets/list_page_state.dart';
import '../../widgets/ops/ops.dart';

class NotificationsPage extends ConsumerStatefulWidget {
  const NotificationsPage({super.key});

  @override
  ConsumerState<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends ConsumerState<NotificationsPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // Always refetch when opening this screen so each user/session sees current data.
      ref.read(notificationsProvider.notifier).load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(notificationsProvider);
    final notifier = ref.read(notificationsProvider.notifier);
    final textSecondary = AppThemeColors.textSecondaryColor(context);
    final textTertiary = AppThemeColors.textTertiaryColor(context);
    final cs = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final face = ModuleCardFace.face(ModuleKind.utility, dark);

    return OpsModuleScaffold(
      atmosphere: ModuleKind.utility,
      title: 'Notifications',
      subtitle: 'Inbox',
      heroTrailing: state.items.isEmpty
          ? null
          : OpsModuleScaffold.heroIconButton(
              context: context,
              icon: Icons.done_all,
              tooltip: 'Mark all read',
              onPressed: () async {
                await notifier.markAllRead();
              },
            ),
      body: RefreshIndicator(
        onRefresh: () => notifier.load(),
        child: ListPageState(
          isLoading: state.isLoading && state.items.isEmpty,
          error: state.error != null && state.items.isEmpty ? state.error : null,
          isEmpty: !state.isLoading && state.error == null && state.items.isEmpty,
          onRetry: () => notifier.load(),
          emptyTitle: 'No notifications',
          emptySubtitle: 'You are all caught up.',
          emptyIcon: Icons.notifications_none_outlined,
          content: ListView.separated(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: AppThemeColors.listPagePadding,
            itemCount: state.items.length,
            separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
            itemBuilder: (context, index) {
              final item = state.items[index];
              final when = _formatWhen(item.createdAt);
              final subtitleParts = <String>[
                if (item.displayMessage.trim().isNotEmpty)
                  item.displayMessage.trim(),
                if (when.isNotEmpty) when,
              ];
              final unreadFill = Color.alphaBlend(
                cs.primary.withValues(alpha: dark ? 0.42 : 0.18),
                face,
              );
              final readFill = Color.alphaBlend(
                (dark ? Colors.black : const Color(0xFFF4F1EC))
                    .withValues(alpha: dark ? 0.55 : 0.72),
                face,
              );
              return CRMCard(
                margin: EdgeInsets.zero,
                backgroundColor: item.isRead ? readFill : unreadFill,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    OpsListCard.iconChip(
                      context,
                      icon: item.isRead
                          ? Icons.notifications_none_outlined
                          : Icons.notifications_outlined,
                      color: item.isRead ? textSecondary : cs.primary,
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.displayTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: item.isRead ? textSecondary : cs.onSurface,
                              fontWeight: item.isRead
                                  ? FontWeight.w500
                                  : FontWeight.w600,
                              fontSize: 15,
                            ),
                          ),
                          if (subtitleParts.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              subtitleParts.join(' · '),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: textSecondary.withValues(
                                  alpha: item.isRead ? 0.7 : 1,
                                ),
                                fontSize: 13,
                                height: 1.3,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    PopupMenuButton<String>(
                      icon: Icon(Icons.more_vert, color: textTertiary),
                      onSelected: (v) async {
                        if (v == 'read' && !item.isRead) {
                          await notifier.markAsRead(item.id);
                        }
                        if (v == 'delete') {
                          await notifier.deleteOne(item.id);
                        }
                      },
                      itemBuilder: (_) => [
                        if (!item.isRead)
                          const PopupMenuItem(
                            value: 'read',
                            child: Text('Mark as read'),
                          ),
                        const PopupMenuItem(
                          value: 'delete',
                          child: Text('Delete'),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  String _formatWhen(DateTime? dt) {
    if (dt == null) return '';
    final local = dt.toLocal();
    final now = DateTime.now();
    final diff = now.difference(local);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '${local.day}/${local.month}/${local.year}';
  }
}
