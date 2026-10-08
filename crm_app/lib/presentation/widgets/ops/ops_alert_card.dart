import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/design_tokens.dart';
import '../crm_card.dart';

/// Dark alert / status card (labor-cost / attendance pattern).
class OpsAlertCard extends StatelessWidget {
  const OpsAlertCard({
    super.key,
    required this.title,
    this.subtitle,
    this.icon = Icons.warning_amber_rounded,
    this.accentColor,
    this.trailing,
    this.onTap,
    this.child,
  });

  final String title;
  final String? subtitle;
  final IconData icon;
  final Color? accentColor;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final accent = accentColor ?? AppColors.amber;
    final onAccent = AppColors.onAccent(accent);

    return CRMCard(
      onTap: onTap,
      padding: const EdgeInsets.all(AppSpacing.cardPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: AppSizes.iconChip,
                height: AppSizes.iconChip,
                decoration: BoxDecoration(
                  color: accent,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Icon(icon, color: onAccent, size: AppSizes.iconChipIcon),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppTypography.cardTitle(context)),
                    if (subtitle != null && subtitle!.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Text(subtitle!, style: AppTypography.bodySmall(context)),
                    ],
                  ],
                ),
              ),
              ?trailing,
            ],
          ),
          if (child != null) ...[
            const SizedBox(height: AppSpacing.md),
            child!,
          ],
        ],
      ),
    );
  }
}
