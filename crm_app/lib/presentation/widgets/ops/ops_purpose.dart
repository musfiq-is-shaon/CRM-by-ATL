import 'package:flutter/material.dart';

import '../../../core/theme/design_tokens.dart';
import '../../../core/theme/module_atmosphere.dart';
import '../app_motion.dart';
import '../crm_card.dart';

/// Tappable briefing row for the dashboard attention feed.
class OpsAttentionTile extends StatelessWidget {
  const OpsAttentionTile({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accent,
    this.index = 0,
    this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color accent;
  final int index;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return StaggeredFadeSlide(
      index: index,
      child: Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
        child: PressableScale(
          onTap: onTap,
          child: Material(
            color: cs.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                    child: Icon(icon, color: accent),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: cs.onSurfaceVariant,
                              ),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, color: cs.onSurfaceVariant),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Section label used by urgency lanes, month groups, and company clusters.
class OpsLaneHeader extends StatelessWidget {
  const OpsLaneHeader({
    super.key,
    required this.title,
    this.count,
    this.accent,
  });

  final String title;
  final int? count;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final ink = ModuleAtmosphere.pageInk(
      ModuleScope.of(context),
      Theme.of(context).brightness,
    );
    final color = accent ?? ink;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.pagePadding,
        AppSpacing.md,
        AppSpacing.pagePadding,
        AppSpacing.xs,
      ),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: ink,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.2,
                  ),
            ),
          ),
          if (count != null) ...[
            const SizedBox(width: 8),
            Text(
              '$count',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: color,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ],
        ],
      ),
    );
  }
}

/// One leave type in the balance strip: days left, then the type name.
class OpsBalanceMeter extends StatelessWidget {
  const OpsBalanceMeter({
    super.key,
    required this.label,
    required this.remaining,
    this.credited,
    this.extra,
    this.accentIndex = 0,
    this.dense = false,
  });

  final String label;
  final double remaining;
  final double? credited;
  final double? extra;
  final int accentIndex;

  /// Smaller type so several balances fit on one row.
  final bool dense;

  static const _lightAccents = <Color>[
    Color(0xFF15803D),
    Color(0xFF3B6FD8),
    Color(0xFF7C3AED),
    Color(0xFFC026D3),
    Color(0xFFB45309),
  ];

  static const _darkAccents = <Color>[
    Color(0xFF86EFAC),
    Color(0xFF93C5FD),
    Color(0xFFC4B5FD),
    Color(0xFFF0ABFC),
    Color(0xFFFCD34D),
  ];

  static String _days(double value) {
    return value.toStringAsFixed(
      value.truncateToDouble() == value ? 0 : 1,
    );
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final muted = ModuleCardFace.subtitle(dark);
    final accents = dark ? _darkAccents : _lightAccents;
    final accent = accents[accentIndex % accents.length];
    final allocated = credited;
    final extraDays = extra ?? 0;
    final caption = [
      if (allocated != null) 'of ${_days(allocated)}',
      if (extraDays > 0) '+${_days(extraDays)}',
    ].join(' ');

    final cell = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          _days(remaining),
          maxLines: 1,
          style: TextStyle(
            fontSize: dense ? 16 : 22,
            fontWeight: FontWeight.w600,
            height: 1,
            color: accent,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: dense ? 10 : 11,
            fontWeight: FontWeight.w600,
            height: 1.1,
            color: muted,
          ),
        ),
        if (caption.isNotEmpty)
          Text(
            caption,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 9,
              height: 1.1,
              color: muted,
            ),
          ),
      ],
    );

    return cell;
  }
}
