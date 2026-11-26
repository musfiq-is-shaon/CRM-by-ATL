import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/design_tokens.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../../data/models/lunch_model.dart';
import '../../providers/lunch_provider.dart';
import '../../widgets/crm_card.dart';
import '../../widgets/error_widget.dart' as app_widgets;
import '../../widgets/loading_widget.dart';
import '../../widgets/ops/ops.dart';
import 'lunch_hub_chrome.dart';
import 'lunch_poll_form_page.dart';
import 'lunch_ui_helpers.dart';

class LunchPollsAdminPage extends ConsumerStatefulWidget {
  const LunchPollsAdminPage({super.key, this.embedded = false});

  /// Hub tab already titles this screen — hide the inner "Polls" heading.
  final bool embedded;

  @override
  ConsumerState<LunchPollsAdminPage> createState() => _LunchPollsAdminPageState();
}

class _LunchPollsAdminPageState extends ConsumerState<LunchPollsAdminPage> {
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load({bool hydrate = false}) async {
    final hadPolls = ref.read(lunchProvider).adminPolls.isNotEmpty;
    if (!hadPolls && mounted) setState(() => _loading = true);
    final now = DateTime.now();
    try {
      await ref.read(lunchProvider.notifier).loadAdminPolls(
        from: now.subtract(const Duration(days: 30)),
        to: now.add(const Duration(days: 7)),
        hydrate: hydrate,
        silent: hadPolls,
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  int _voteTotal(LunchPoll poll) => poll.totalVoteCount;

  bool _isToday(LunchPoll poll) {
    final date = poll.date?.toLocal();
    if (date == null) return false;
    final now = DateTime.now();
    return date.year == now.year && date.month == now.month && date.day == now.day;
  }

  Future<void> _openCreatePoll() async {
    final saved = await showLunchPollFormSheet(context, ref);
    if (saved && mounted) await _load();
  }

  Future<void> _openEditPoll(LunchPoll poll) async {
    final saved = await showLunchPollFormSheet(context, ref, existing: poll);
    if (saved && mounted) await _load();
  }

  bool _canClosePoll(LunchPoll poll) => poll.canAdminClosePoll;

  Future<void> _closePollCard(LunchPoll poll) async {
    final confirmed = await showBlurDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Close poll?'),
        content: Text(
          'Close "${poll.title}"? Employees will no longer be able to vote.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Close poll'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      await ref.read(lunchProvider.notifier).closePoll(poll.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Poll closed')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not close poll: $e')),
      );
    }
  }

  Future<void> _confirmDeletePoll(LunchPoll poll) async {
    final cs = Theme.of(context).colorScheme;
    final textPrimary = AppThemeColors.textPrimaryColor(context);
    final ok = await showBlurDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete poll', style: TextStyle(color: textPrimary)),
        content: Text(
          'Delete "${poll.title}"? This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: cs.error),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await ref.read(lunchProvider.notifier).deletePoll(poll.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Poll deleted')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not delete poll: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(lunchProvider);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary = dark
        ? LunchCardTone.title(true)
        : AppThemeColors.textPrimaryColor(context);
    final textSecondary = dark
        ? LunchCardTone.subtitle(true)
        : AppThemeColors.textSecondaryColor(context);

    final today = state.adminPolls.where(_isToday).toList();
    final older = state.adminPolls.where((p) => !_isToday(p)).toList();

    return RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            padding: AppThemeColors.pagePaddingAll,
            children: [
              if (!widget.embedded)
                const LunchPageTitle(
                  title: 'Polls',
                  subtitle: 'Create and manage daily lunch polls.',
                ),
              if (!widget.embedded) const SizedBox(height: AppSpacing.md),
              if (_loading && state.adminPolls.isEmpty)
                const ListSkeletonLoader(itemCount: 4, shrinkWrap: true)
              else if (state.adminPollsError != null && state.adminPolls.isEmpty)
                app_widgets.ErrorWidget(
                  message: state.adminPollsError!,
                  onRetry: _load,
                )
              else if (state.adminPolls.isEmpty)
                app_widgets.EmptyStateWidget(
                  title: 'No polls yet',
                  subtitle: 'Create your first lunch poll for the team',
                  icon: Icons.poll_outlined,
                  buttonText: 'Create poll',
                  onButtonPressed: _openCreatePoll,
                )
              else ...[
                for (final poll in today)
                  Padding(
                    padding: AppThemeColors.cardListItemMargin,
                    child: _buildPollCard(
                      poll,
                      featured: true,
                      textPrimary: textPrimary,
                      textSecondary: textSecondary,
                    ),
                  ),
                if (older.isNotEmpty) ...[
                  if (today.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      'Older polls',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: textSecondary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                  for (final poll in older)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _buildPollCard(
                        poll,
                        featured: false,
                        textPrimary: textPrimary,
                        textSecondary: textSecondary,
                      ),
                    ),
                ],
              ],
              const SizedBox(height: 96),
            ],
          ),
        );
  }

  Widget _buildPollCard(
    LunchPoll poll, {
    required bool featured,
    required Color textPrimary,
    required Color textSecondary,
  }) {
    final votes = _voteTotal(poll);
    final dateLabel = poll.date == null
        ? null
        : DateFormat('EEE, MMM d').format(poll.date!.toLocal());
    final endLabel = poll.endTime != null && poll.endTime!.isNotEmpty
        ? formatLunchEndTimeDisplay(poll.endTime)
        : null;
    final deadline = lunchPollCountdownDeadline(poll);

    return LunchPollNowBuilder(
      deadline: poll.isVotingOpen ? deadline : null,
      builder: (context, now) {
        final remaining = deadline?.difference(now);
        final countdown = poll.isVotingOpen && remaining != null
            ? formatLunchPollRemaining(remaining)
            : null;
        final meta = [
          ?dateLabel,
          '$votes ${votes == 1 ? 'vote' : 'votes'}',
          ?endLabel,
          ?countdown,
        ].join('  ·  ');
        final closeButton = _canClosePoll(poll)
            ? TextButton(
                onPressed: () => _closePollCard(poll),
                style: TextButton.styleFrom(
                  foregroundColor: Theme.of(context).colorScheme.error,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text('Close'),
              )
            : null;

    return CRMCard(
      padding: EdgeInsets.fromLTRB(16, featured ? 16 : 12, 4, featured ? 8 : 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () => _openEditPoll(poll),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        poll.title,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: textPrimary,
                          fontSize: featured ? 22 : 16,
                          height: 1.1,
                          letterSpacing: -0.4,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        meta,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                lunchPollStatusBadge(poll.effectiveStatus),
              ],
            ),
          ),
          Row(
            children: [
              const Spacer(),
              ?closeButton,
              PopupMenuButton<String>(
                icon: Icon(Icons.more_vert, color: textSecondary, size: 20),
                onSelected: (v) async {
                  if (v == 'edit') {
                    await _openEditPoll(poll);
                  } else if (v == 'votes') {
                    showLunchPollVotesSheet(context, poll);
                  } else if (v == 'delete') {
                    await _confirmDeletePoll(poll);
                  }
                },
                itemBuilder: (ctx) => [
                  const PopupMenuItem(value: 'edit', child: Text('Edit')),
                  if (poll.totalVoteCount > 0)
                    const PopupMenuItem(value: 'votes', child: Text('View votes')),
                  PopupMenuItem(
                    value: 'delete',
                    child: Text(
                      'Delete poll',
                      style: TextStyle(color: Theme.of(ctx).colorScheme.error),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
      },
    );
  }
}
