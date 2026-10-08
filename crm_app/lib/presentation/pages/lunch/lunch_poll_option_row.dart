import 'package:flutter/material.dart';

import '../../../core/theme/app_theme_colors.dart';
import '../../../core/theme/design_tokens.dart';
import '../../../data/models/lunch_model.dart';
import '../../widgets/avatar_widget.dart';
import '../../widgets/crm_card.dart';
import 'lunch_ui_helpers.dart';

/// Compact poll choice: kind rail, share, and who voted.
class LunchPollOptionCard extends StatelessWidget {
  const LunchPollOptionCard({
    super.key,
    required this.option,
    required this.selected,
    required this.totalVotes,
    required this.enabled,
    required this.onTap,
    this.compact = false,
    this.dimmed = false,
  });

  final LunchPollOption option;
  final bool selected;
  final int totalVotes;
  final bool enabled;
  final VoidCallback? onTap;
  final bool compact;
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary = LunchCardTone.title(dark);
    final count = option.effectiveVoteCount;
    final fraction = totalVotes > 0 ? count / totalVotes : 0.0;
    final inactive = dimmed && !selected;
    final share = fraction.clamp(0.0, 1.0);
    final track = dark ? const Color(0xFF3A3A3A) : const Color(0xFFE4E0D8);
    final bar = selected
        ? lunchBrandOrange
        : (count > 0 ? lunchBrandGreen : track);

    return Padding(
      padding: EdgeInsets.only(bottom: compact ? 12 : 14),
      child: Opacity(
        opacity: inactive ? 0.48 : 1,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: enabled ? onTap : null,
            enableFeedback: false,
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      if (selected) ...[
                        const Icon(
                          Icons.check_rounded,
                          size: 18,
                          color: lunchBrandOrange,
                        ),
                        const SizedBox(width: 4),
                      ],
                      Expanded(
                        child: Text(
                          option.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: compact ? 14 : 15,
                            fontWeight: FontWeight.w500,
                            color: textPrimary,
                            height: 1.2,
                          ),
                        ),
                      ),
                      if (option.voters.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        LunchVoterAvatarStack(
                          voters: option.voters,
                          compact: true,
                        ),
                      ],
                      const SizedBox(width: 8),
                      Text(
                        '$count',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: textPrimary,
                          height: 1,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: SizedBox(
                      height: 6,
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(end: share),
                        duration: const Duration(milliseconds: 280),
                        curve: Curves.easeOutCubic,
                        builder: (context, value, _) {
                          return LinearProgressIndicator(
                            value: count == 0 ? 0 : value,
                            minHeight: 6,
                            backgroundColor: track,
                            color: bar,
                          );
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Single poll choice row — radio, label, vote bar, voter avatars (web parity).
class LunchPollOptionRow extends StatelessWidget {
  const LunchPollOptionRow({
    super.key,
    required this.option,
    required this.selected,
    required this.totalVotes,
    required this.enabled,
    required this.onTap,
    this.compact = false,
  });

  final LunchPollOption option;
  final bool selected;
  final int totalVotes;
  final bool enabled;
  final VoidCallback? onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final textSecondary = LunchCardTone.subtitle(dark);
    final voteAccent = enabled
        ? (dark ? const Color(0xFFC4B5FD) : const Color(0xFF4F46E5))
        : textSecondary.withValues(alpha: 0.45);
    final count = option.effectiveVoteCount;
    final fraction = totalVotes > 0 ? count / totalVotes : 0.0;
    final labelColor = enabled ? LunchCardTone.title(dark) : textSecondary;
    final radioColor = voteAccent;
    final rowPad = compact ? 5.0 : 10.0;
    final radioSize = compact ? 20.0 : 22.0;
    final labelSize = compact ? 13.0 : 14.0;
    final gap = compact ? 4.0 : 8.0;
    final barHeight = compact ? 6.0 : 8.0;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        child: Opacity(
          opacity: enabled ? 1 : 0.55,
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: rowPad),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: EdgeInsets.only(top: compact ? 1 : 2),
                  child: Icon(
                    selected
                        ? Icons.radio_button_checked
                        : Icons.radio_button_off_outlined,
                    size: radioSize,
                    color: radioColor,
                  ),
                ),
                SizedBox(width: compact ? 8 : 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        option.label,
                        style: TextStyle(
                          fontSize: labelSize,
                          fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                          color: labelColor,
                        ),
                      ),
                      SizedBox(height: gap),
                      Row(
                        children: [
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: fraction.clamp(0.0, 1.0),
                                minHeight: barHeight,
                                backgroundColor: LunchCardTone.well(dark),
                                color: voteAccent,
                              ),
                            ),
                          ),
                          SizedBox(width: compact ? 6 : 8),
                          Text(
                            '$count',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: compact ? 12 : 13,
                              color: labelColor,
                            ),
                          ),
                        ],
                      ),
                      if (option.voters.isNotEmpty) ...[
                        SizedBox(height: gap),
                        LunchVoterAvatarStack(
                          voters: option.voters,
                          compact: compact,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class LunchVoterAvatarStack extends StatelessWidget {
  const LunchVoterAvatarStack({super.key, required this.voters, this.compact = false});

  final List<LunchOptionVoter> voters;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final shown = voters.take(6).toList();
    final size = compact ? 20.0 : 24.0;
    final step = compact ? 16.0 : 20.0;
    final stackHeight = compact ? 22.0 : 28.0;
    final extra = voters.length > shown.length;
    final slots = shown.length + (extra ? 1 : 0);
    final width = slots <= 1 ? size : size + (slots - 1) * step;
    return SizedBox(
      width: width,
      height: stackHeight,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (var i = 0; i < shown.length; i++)
            Positioned(
              left: i * step,
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AppThemeColors.cardColor(context),
                    width: compact ? 1.5 : 2,
                  ),
                ),
                child: AvatarWidget(name: shown[i].name, size: size),
              ),
            ),
          if (voters.length > 6)
            Positioned(
              left: shown.length * step,
              child: CircleAvatar(
                radius: compact ? 10 : 12,
                backgroundColor: LunchCardTone.well(
                  Theme.of(context).brightness == Brightness.dark,
                ),
                child: Text(
                  '+${voters.length - 6}',
                  style: TextStyle(
                    fontSize: compact ? 8 : 9,
                    fontWeight: FontWeight.w600,
                    color: LunchCardTone.title(
                      Theme.of(context).brightness == Brightness.dark,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Type selector chips for poll form (OFFICE MENU / PERSONAL / OFF).
class LunchOptionTypeSelector extends StatelessWidget {
  const LunchOptionTypeSelector({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final LunchOptionKind selected;
  final ValueChanged<LunchOptionKind> onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: LunchOptionKind.values
          .where((k) => k != LunchOptionKind.other)
          .map(
            (kind) => _TypeChip(
              label: lunchOptionKindLabel(kind),
              kind: kind,
              selected: selected == kind,
              onTap: () => onChanged(kind),
            ),
          )
          .toList(),
    );
  }
}

class _TypeChip extends StatelessWidget {
  const _TypeChip({
    required this.label,
    required this.kind,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final LunchOptionKind kind;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final accent = dark ? const Color(0xFFC4B5FD) : const Color(0xFF4F46E5);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: accent.withValues(alpha: selected ? 0.15 : 0.08),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: selected ? accent : accent.withValues(alpha: 0.35),
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: accent,
            letterSpacing: 0.2,
          ),
        ),
      ),
    );
  }
}
