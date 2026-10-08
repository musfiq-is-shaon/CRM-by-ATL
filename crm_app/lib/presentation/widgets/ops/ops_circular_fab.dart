import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/services/app_haptics.dart';
import '../../../core/theme/app_colors.dart';

/// Coral circular `+` FAB (ops-dashboard language).
class OpsCircularFab extends StatelessWidget {
  const OpsCircularFab({
    super.key,
    required this.onPressed,
    this.icon = Icons.add_rounded,
    this.tooltip,
    this.heroTag,
    this.backgroundColor,
    this.foregroundColor,
    this.haptic = true,
  });

  final VoidCallback onPressed;
  final IconData icon;
  final String? tooltip;
  final Object? heroTag;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final bool haptic;

  @override
  Widget build(BuildContext context) {
    final bg = backgroundColor ?? Theme.of(context).colorScheme.primary;
    final fg = foregroundColor ?? AppColors.onAccent(bg);

    return FloatingActionButton(
      heroTag: heroTag,
      tooltip: tooltip,
      backgroundColor: bg,
      foregroundColor: fg,
      elevation: 4,
      highlightElevation: 8,
      shape: const CircleBorder(),
      onPressed: () {
        if (haptic) {
          AppHaptics.holdComplete();
          HapticFeedback.selectionClick();
        }
        onPressed();
      },
      child: Icon(icon, size: 28),
    );
  }
}
