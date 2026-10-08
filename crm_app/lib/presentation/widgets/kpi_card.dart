import 'package:flutter/material.dart';

import '../../core/theme/app_theme_colors.dart';
import '../../core/theme/design_tokens.dart';
import '../../core/theme/theme_extensions.dart';
import 'crm_card.dart';

class KPICard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color? iconColor;
  final String? subtitle;
  final String? changeLabel;
  final bool? changePositive;
  final VoidCallback? onTap;
  final Color? backgroundColor;

  const KPICard({
    super.key,
    required this.title,
    required this.value,
    required this.icon,
    this.iconColor,
    this.subtitle,
    this.changeLabel,
    this.changePositive,
    this.onTap,
    this.backgroundColor,
  });

  @override
  Widget build(BuildContext context) {
    final cardColor = backgroundColor ?? Colors.transparent;
    final textTertiary = AppThemeColors.textTertiaryColor(context);
    final cs = Theme.of(context).colorScheme;
    final accent = iconColor ?? context.colors.primary;
    final tonal = AppThemeColors.tonalForAccent(context, accent);
    final shadows = context.isDark
        ? AppElevation.cardDark(accent)
        : AppElevation.cardLight;
    final filled = backgroundColor != null;

    final tile = ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: Stack(
        children: [
          Container(
      padding: const EdgeInsets.all(AppSpacing.cardPadding),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: null,
        boxShadow: filled ? shadows : null,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          splashColor: cs.primary.withValues(alpha: 0.08),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    width: AppSizes.iconChip,
                    height: AppSizes.iconChip,
                    decoration: BoxDecoration(
                      color: filled
                          ? Colors.black.withValues(alpha: 0.12)
                          : tonal.background,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                    child: Icon(
                      icon,
                      color: filled
                          ? AppThemeColors.textPrimaryColor(context)
                          : tonal.foreground,
                      size: AppSizes.iconChipIcon,
                    ),
                  ),
                  if (changeLabel != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: (changePositive ?? true)
                            ? cs.secondary.withValues(alpha: 0.2)
                            : cs.error.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                      ),
                      child: Text(
                        changeLabel!,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: (changePositive ?? true)
                              ? cs.secondary
                              : cs.error,
                        ),
                      ),
                    )
                  else if (onTap != null)
                    Icon(
                      Icons.north_east_rounded,
                      size: 18,
                      color: textTertiary,
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Text(value, style: AppTypography.kpiNumber(context)),
              const SizedBox(height: AppSpacing.xs),
              Text(
                title.toUpperCase(),
                style: AppTypography.kpiLabel(context),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(subtitle!, style: AppTypography.caption(context)),
              ],
            ],
          ),
        ),
      ),
          ),
        ],
      ),
    );
    if (filled) return tile;
    return CRMCard(
      padding: EdgeInsets.zero,
      child: tile,
    );
  }
}
