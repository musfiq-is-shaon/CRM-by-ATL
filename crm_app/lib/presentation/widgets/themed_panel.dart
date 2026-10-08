import 'package:flutter/material.dart';

import '../../core/theme/design_tokens.dart';
import 'crm_card.dart';

/// Static panel matching [CRMCard] surface + border (no tap / ink).
/// Use for grouped content so visuals stay consistent with cards across the app.
class ThemedPanel extends StatelessWidget {
  const ThemedPanel({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.borderRadius = AppRadius.lg,
    this.hasShadow = false,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double borderRadius;
  final bool hasShadow;

  @override
  Widget build(BuildContext context) {
    return CRMCard(
      margin: margin,
      padding: padding ?? const EdgeInsets.all(AppSpacing.md),
      borderRadius: borderRadius,
      hasShadow: hasShadow,
      child: child,
    );
  }
}
