import 'dart:async' show unawaited;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../../core/theme/design_tokens.dart';
import '../../../data/models/lunch_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/lunch_provider.dart';
import '../../widgets/crm_card.dart';
import '../../widgets/error_widget.dart' as app_widgets;
import '../../widgets/loading_widget.dart';
import 'lunch_poll_option_row.dart';
import 'lunch_ui_helpers.dart';
import 'lunch_vote_history_sheet.dart';

class LunchMyLunchPage extends ConsumerStatefulWidget {
  const LunchMyLunchPage({super.key, this.embedded = false});

  /// Hub hero is the masthead — hide the inner "Today's lunch" title.
  final bool embedded;

  @override
  ConsumerState<LunchMyLunchPage> createState() => _LunchMyLunchPageState();
}

class _LunchMyLunchPageState extends ConsumerState<LunchMyLunchPage> {
  late DateTime _balanceMonth;

  @override
  void initState() {
    super.initState();
    _balanceMonth = DateTime(DateTime.now().year, DateTime.now().month);
    WidgetsBinding.instance.addPostFrameCallback((_) => _bootstrap());
  }

  Future<void> _bootstrap() async {
    final n = ref.read(lunchProvider.notifier);
    // Coalesce with shell bootstrap — force:true raced _todayPollsRequestId.
    await n.bootstrapUser();
    unawaited(n.loadSettings(silent: true));
    unawaited(n.loadMyBalance(month: _monthKey(_balanceMonth), silent: true));
  }

  Future<void> _refresh() async {
    final n = ref.read(lunchProvider.notifier);
    await Future.wait([
      n.loadTodayPolls(),
      n.loadMyBalance(month: _monthKey(_balanceMonth)),
    ]);
  }

  String _monthKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(lunchProvider);
    final user = ref.watch(authProvider).user;
    final textPrimary = AppThemeColors.textPrimaryColor(context);
    final textSecondary = AppThemeColors.textSecondaryColor(context);

    ref.listen(lunchProvider, (prev, next) {
      if (next.error != null &&
          prev?.error != next.error &&
          next.todayPolls.isNotEmpty &&
          context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(next.error!)),
        );
        ref.read(lunchProvider.notifier).clearError();
      }
    });

    if (state.status == LunchLoadStatus.loading && state.todayPolls.isEmpty) {
      return const LunchMyLunchSkeleton();
    }

    if (state.status == LunchLoadStatus.error && state.todayPolls.isEmpty) {
      return app_widgets.ErrorWidget(
        message: state.error ?? 'Could not load lunch polls',
        onRetry: _bootstrap,
      );
    }

    final polls = state.todayPolls;
    final userName = user?.name ?? 'You';
    final balanceLoading = state.myBalanceLoading ||
        state.myBalanceMonth != _monthKey(_balanceMonth);

    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        padding: AppThemeColors.pagePaddingAll,
        children: [
          if (!widget.embedded) ...[
            const LunchModuleHeader(),
            const SizedBox(height: AppSpacing.sm),
          ],
          if (polls.isEmpty)
            CRMCard(
              child: Column(
                children: [
                  AppThemeColors.iconChip(
                    context,
                    icon: Icons.lunch_dining_outlined,
                    accent: textSecondary,
                    size: 52,
                    iconSize: 26,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'No lunch poll today',
                    style: AppTypography.sectionTitle(context)?.copyWith(
                          color: textPrimary,
                        ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Check back later — your team admin may publish a poll soon.',
                    style: TextStyle(color: textSecondary, fontSize: 13),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            )
          else
            for (var i = 0; i < polls.length; i++) ...[
              if (i > 0) const SizedBox(height: AppSpacing.md),
              _TodayPollCard(
                key: ValueKey(polls[i].id),
                poll: polls[i],
                userName: userName,
              ),
            ],
          const SizedBox(height: AppSpacing.md),
          _MonthBalanceLine(
            loading: balanceLoading,
            amount: balanceLoading ? null : state.myBalance?.monthNetChange,
            onTap: () => showLunchVoteHistorySheet(context),
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
      ),
    );
  }
}

class _TodayPollCard extends ConsumerWidget {
  const _TodayPollCard({
    super.key,
    required this.poll,
    required this.userName,
  });

  final LunchPoll poll;
  final String userName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(lunchProvider);
    final voting = state.votingPollId == poll.id;
    final livePoll = state.todayPolls
        .where((p) => p.id == poll.id)
        .fold<LunchPoll?>(null, (_, p) => p) ??
        poll;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary = LunchCardTone.title(dark);
    final textSecondary = LunchCardTone.subtitle(dark);
    final deadline = lunchPollCountdownDeadline(livePoll);

    return LunchPollNowBuilder(
      deadline: deadline,
      builder: (context, now) {
        final canVote = livePoll.isVotingOpen;
        final myOptionId = livePoll.scopedMyVote?.optionId;
        final hasVoted = myOptionId != null && myOptionId.isNotEmpty;
        final optionsLocked =
            voting || (hasVoted && !livePoll.allowsVoteChanges) || !canVote;
        final options = livePoll.mergedOptions;
        final total = livePoll.totalVoteCount;
        final endLabel = livePoll.endTime != null && livePoll.endTime!.isNotEmpty
            ? formatLunchEndTimeDisplay(livePoll.endTime)
            : null;
        final pollClosed = !canVote;
        final remaining = deadline?.difference(now);
        final countdownLabel = (remaining != null && !pollClosed)
            ? formatLunchPollRemaining(remaining)
            : null;

        final statusLine = livePoll.isCancelled
            ? 'Poll cancelled'
            : pollClosed
                ? 'Poll ended'
                : countdownLabel != null
                    ? (endLabel != null
                        ? 'Closes $endLabel · $countdownLabel'
                        : countdownLabel)
                    : (endLabel != null ? 'Closes $endLabel' : 'Poll open');
        final votedAt = livePoll.scopedMyVote?.votedAt;
        final countdownUrgent = remaining != null &&
            !pollClosed &&
            remaining.inMinutes < 5 &&
            remaining.inSeconds > 0;
        final statusColor = countdownUrgent
            ? Theme.of(context).colorScheme.error
            : textSecondary;

        return CRMCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            userName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: textPrimary,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            poll.title,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: textPrimary,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Icon(
                Icons.schedule_rounded,
                size: 14,
                color: statusColor,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  statusLine,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: statusColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (options.isEmpty)
            Text('No menu options yet', style: TextStyle(color: textSecondary))
          else
            Column(
              children: [
                for (final opt in options)
                  LunchPollOptionCard(
                    key: ValueKey('poll-${poll.id}-opt-${opt.id}-${opt.label}'),
                    option: opt,
                    selected: myOptionId != null &&
                        myOptionId.isNotEmpty &&
                        opt.id.isNotEmpty &&
                        myOptionId == opt.id,
                    totalVotes: total,
                    enabled: !optionsLocked && opt.id.isNotEmpty,
                    onTap: () async {
                      final optionId = opt.id;
                      if (optionId.isEmpty) {
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Menu option unavailable — pull to refresh',
                            ),
                          ),
                        );
                        return;
                      }
                      if (optionsLocked) {
                        if (!canVote) {
                          showLunchVoteDisabledMessage(context, livePoll);
                        } else if (hasVoted && !livePoll.allowsVoteChanges) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Vote changes are not allowed'),
                            ),
                          );
                        }
                        return;
                      }
                      if (!livePoll.allowsVoteChanges &&
                          myOptionId != null &&
                          myOptionId != optionId) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Vote changes are not allowed'),
                          ),
                        );
                        return;
                      }
                      await ref
                          .read(lunchProvider.notifier)
                          .vote(poll.id, optionId);
                    },
                  ),
              ],
            ),
          if (voting)
            const Padding(
              padding: EdgeInsets.only(top: 4, bottom: 6),
              child: LinearProgressIndicator(minHeight: 2),
            ),
          if (votedAt != null)
            Align(
              alignment: Alignment.centerRight,
              child: Text(
                formatLunchVoteTime(votedAt),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: textSecondary,
                ),
              ),
            ),
          if (total > 0)
            Center(
              child: TextButton(
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  foregroundColor: lunchBrandGreen,
                ),
                onPressed: () => showLunchPollVotesSheet(context, livePoll),
                child: const Text(
                  'View votes',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
              ),
            ),
        ],
      ),
    );
      },
    );
  }
}

class _MonthBalanceLine extends StatelessWidget {
  const _MonthBalanceLine({
    required this.loading,
    required this.amount,
    required this.onTap,
  });

  final bool loading;
  final num? amount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textPrimary = AppThemeColors.textPrimaryColor(context);
    final textSecondary = AppThemeColors.textSecondaryColor(context);
    final value = loading || amount == null
        ? '…'
        : '$amount ${AppConstants.currencySymbol}';

    return CRMCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Text(
            'This month',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: textPrimary,
            ),
          ),
          const Spacer(),
          Text(
            value,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: textSecondary,
            ),
          ),
          Icon(Icons.chevron_right, color: textSecondary),
        ],
      ),
    );
  }
}
