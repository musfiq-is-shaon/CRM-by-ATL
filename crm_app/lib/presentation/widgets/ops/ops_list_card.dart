import 'package:flutter/material.dart';

import '../../../core/theme/design_tokens.dart';
import '../../../core/theme/module_atmosphere.dart';
import '../app_motion.dart';
import '../crm_card.dart';

/// Chunky avatar/icon row with optional trailing pill (Workers pattern).
class OpsListCard extends StatelessWidget {
  const OpsListCard({
    super.key,
    required this.title,
    this.titleColor,
    this.strikeTitle = false,
    this.subtitle,
    this.subtitleColor,
    this.leading,
    this.trailing,
    this.onTap,
    this.showChevron = true,
    this.padding,
    this.margin,
    this.staggerIndex,
    this.below,
    this.detail,
  });

  final String title;
  final Color? titleColor;
  final bool strikeTitle;
  final String? subtitle;
  final Color? subtitleColor;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool showChevron;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  /// When set, plays a staggered fade-slide entrance.
  final int? staggerIndex;
  /// Full-width facts under the title row, so they are not squeezed by the trailing chip.
  final Widget? below;
  /// Facts under the title, in the same column, so they line up with the title.
  final Widget? detail;

  /// Circular icon chip for list leading slots.
  static Widget iconChip(
    BuildContext context, {
    required IconData icon,
    Color? color,
  }) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final dashboard = ModuleScope.of(context) == ModuleKind.dashboard;
    final accent = color ??
        (dashboard
            ? DashboardCardTone.icon(dark)
            : ModuleAtmosphere.signature(ModuleScope.of(context)));
    return Container(
      width: 32,
      height: 32,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: dashboard
            ? DashboardCardTone.iconWell(dark)
            : (dark
                ? Colors.white.withValues(alpha: 0.10)
                : (ModuleScope.of(context) == ModuleKind.settings
                    ? const Color(0xFFE7E2DA)
                    : ModuleCardFace.edge(ModuleScope.of(context), false))),
      ),
      child: Icon(
        icon,
        color: dashboard && color == null
            ? DashboardCardTone.icon(dark)
            : (dark && !dashboard ? Colors.white : accent),
        size: 16,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final kind = ModuleScope.of(context);
    final textPrimary = switch (kind) {
      ModuleKind.dashboard => DashboardCardTone.title(dark),
      ModuleKind.attendance => AttendanceCardTone.title(dark),
      ModuleKind.lunch => LunchCardTone.title(dark),
      ModuleKind.tasks => TaskCardInk.title(dark),
      _ => ModuleCardFace.title(dark),
    };
    final textSecondary = switch (kind) {
      ModuleKind.dashboard => DashboardCardTone.subtitle(dark),
      ModuleKind.attendance => AttendanceCardTone.subtitle(dark),
      ModuleKind.lunch => LunchCardTone.subtitle(dark),
      ModuleKind.tasks => TaskCardInk.meta(dark),
      _ => ModuleCardFace.subtitle(dark),
    };
    final showMark = showChevron && onTap != null && trailing == null;

    final row = Row(
        crossAxisAlignment: detail == null
            ? CrossAxisAlignment.center
            : CrossAxisAlignment.start,
        children: [
          if (leading != null) ...[
            leading!,
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: AppTypography.cardTitle(context)?.copyWith(
                    color: titleColor ?? textPrimary,
                    fontSize: 15,
                    height: 1.15,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.2,
                    decoration: strikeTitle ? TextDecoration.lineThrough : null,
                    decorationColor: titleColor ?? textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: AppTypography.bodySmall(context)?.copyWith(
                      color: subtitleColor ?? textSecondary,
                      fontSize: 12,
                      height: 1.2,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
                if (detail != null) ...[
                  const SizedBox(height: 4),
                  detail!,
                ],
              ],
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: AppSpacing.sm),
            trailing!,
          ],
          if (showMark) ...[
            const SizedBox(width: AppSpacing.xs),
            Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: textSecondary,
            ),
          ],
        ],
      );
    final card = CRMCard(
      margin: margin ?? const EdgeInsets.only(bottom: 6),
      padding: padding ?? const EdgeInsets.fromLTRB(12, 8, 10, 8),
      onTap: onTap,
      child: below == null
          ? row
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                row,
                const SizedBox(height: 4),
                below!,
              ],
            ),
    );

    if (staggerIndex == null) return card;
    return StaggeredFadeSlide(index: staggerIndex!, child: card);
  }
}
