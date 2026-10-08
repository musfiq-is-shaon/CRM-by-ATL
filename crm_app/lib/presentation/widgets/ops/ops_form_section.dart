import 'package:flutter/material.dart';

import '../../../core/theme/design_tokens.dart';
import '../../../core/theme/module_atmosphere.dart';
import '../crm_card.dart';

/// Chunky section card for form field groups.
class OpsFormSection extends StatelessWidget {
  const OpsFormSection({
    super.key,
    required this.children,
    this.title,
    this.subtitle,
    this.padding,
    this.margin,
  });

  final String? title;
  final String? subtitle;
  final List<Widget> children;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final kind = ModuleScope.of(context);
    final titleInk = ModuleCardFace.title(dark);
    final subtitleInk = ModuleCardFace.subtitle(dark);
    final mark = ModuleCardFace.mark(kind, dark);
    return CRMCard(
      margin: margin ?? const EdgeInsets.only(bottom: AppSpacing.md),
      padding: padding ?? const EdgeInsets.fromLTRB(14, 10, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null) ...[
            Text(
              title!.toUpperCase(),
              style: AppTypography.labelCaps(context, titleInk)?.copyWith(
                letterSpacing: 1.1,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerLeft,
              child: Container(
                width: 28,
                height: 2,
                decoration: BoxDecoration(
                  color: mark,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                subtitle!,
                style: AppTypography.bodySmall(context)?.copyWith(
                  color: subtitleInk,
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.sm),
          ],
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0 &&
                !_isSpacer(children[i]) &&
                !_isSpacer(children[i - 1]))
              const SizedBox(height: AppSpacing.sm),
            children[i],
          ],
        ],
      ),
    );
  }
}

bool _isSpacer(Widget child) => child is SizedBox && child.width == null;

/// Two or more short fields sharing one row.
class OpsFormRow extends StatelessWidget {
  const OpsFormRow({
    super.key,
    required this.children,
    this.gap = AppSpacing.sm,
  });

  final List<Widget> children;
  final double gap;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) SizedBox(width: gap),
          Expanded(child: children[i]),
        ],
      ],
    );
  }
}
