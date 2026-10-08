import 'package:flutter/material.dart';

import '../../../core/theme/design_tokens.dart';
import '../kpi_card.dart';

class OpsMetricItem {
  const OpsMetricItem({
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

  final String title;
  final String value;
  final IconData icon;
  final Color? iconColor;
  final String? subtitle;
  final String? changeLabel;
  final bool? changePositive;
  final VoidCallback? onTap;
  final Color? backgroundColor;
}

/// Horizontal 2–3 KPI tiles for dashboard / hub summaries.
class OpsMetricStrip extends StatelessWidget {
  const OpsMetricStrip({
    super.key,
    required this.items,
    this.padding = const EdgeInsets.symmetric(horizontal: AppSpacing.pagePadding),
    this.gap = AppSpacing.md,
  });

  final List<OpsMetricItem> items;
  final EdgeInsetsGeometry padding;
  final double gap;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: padding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) SizedBox(width: gap),
            Expanded(
              child: KPICard(
                title: items[i].title,
                value: items[i].value,
                icon: items[i].icon,
                iconColor: items[i].iconColor,
                subtitle: items[i].subtitle,
                changeLabel: items[i].changeLabel,
                changePositive: items[i].changePositive,
                onTap: items[i].onTap,
                backgroundColor: items[i].backgroundColor,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
