import 'package:flutter/material.dart';

import '../../../core/theme/design_tokens.dart';
import '../crm_button.dart';
import '../crm_card.dart';

/// Chunky empty / skeleton states matching ops cards.
class OpsEmptyState extends StatelessWidget {
  const OpsEmptyState({
    super.key,
    required this.title,
    required this.subtitle,
    this.icon = Icons.inbox_outlined,
    this.buttonText,
    this.onButtonPressed,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final String? buttonText;
  final VoidCallback? onButtonPressed;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: CRMCard(
          padding: const EdgeInsets.all(AppSpacing.xxl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: AppSizes.emptyStateIconBox,
                height: AppSizes.emptyStateIconBox,
                decoration: BoxDecoration(
                  color: cs.primary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(AppRadius.xl),
                ),
                child: Icon(
                  icon,
                  size: AppSizes.emptyStateIcon,
                  color: cs.primary,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(
                title,
                style: AppTypography.screenTitle(context),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                subtitle,
                style: AppTypography.bodySmall(context),
                textAlign: TextAlign.center,
              ),
              if (buttonText != null && onButtonPressed != null) ...[
                const SizedBox(height: AppSpacing.xl),
                CRMButton(
                  text: buttonText!,
                  onPressed: onButtonPressed,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Chunky list skeleton matching [OpsListCard] geometry.
class OpsListSkeleton extends StatelessWidget {
  const OpsListSkeleton({super.key, this.itemCount = 6});

  final int itemCount;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final base = cs.surfaceContainerHighest;

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.pagePadding,
        AppSpacing.md,
        AppSpacing.pagePadding,
        AppSpacing.xxl,
      ),
      itemCount: itemCount,
        itemBuilder: (_, _) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.listItemGap),
        child: Container(
          height: 76,
          decoration: BoxDecoration(
            color: base,
            borderRadius: BorderRadius.circular(AppRadius.lg),
          ),
        ),
      ),
    );
  }
}
