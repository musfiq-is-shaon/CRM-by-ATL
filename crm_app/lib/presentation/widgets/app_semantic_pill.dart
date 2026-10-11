import 'package:flutter/material.dart';

import '../../core/theme/theme_extensions.dart';
import 'status_badge.dart';

enum AppSemanticTone { info, success, warning, danger }

/// Small semantic pill for statuses/tags with theme-safe contrast.
class AppSemanticPill extends StatelessWidget {
  const AppSemanticPill({
    super.key,
    required this.label,
    this.tone = AppSemanticTone.info,
    this.compact = true,
  });

  final String label;
  final AppSemanticTone tone;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final dark = context.themeDark;
    final status = switch (tone) {
      AppSemanticTone.info => StatusTone.active,
      AppSemanticTone.success => StatusTone.good,
      AppSemanticTone.warning => StatusTone.warn,
      AppSemanticTone.danger => StatusTone.bad,
    };
    final fg = StatusInk.foreground(dark, status);
    final bg = StatusInk.background(dark, status);

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 10 : 12,
        vertical: compact ? 5 : 6,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: compact ? 11 : 12,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.2,
          color: fg,
        ),
      ),
    );
  }
}
