import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/design_tokens.dart';
import '../../../core/theme/module_atmosphere.dart';
import '../matte_glass.dart';

/// Compact glass chips for module hero bottoms (purpose identity).
class OpsHeroChips extends StatelessWidget {
  const OpsHeroChips({super.key, required this.chips, this.onHero = true});

  final List<OpsHeroChipData> chips;

  /// Glass chips for a saturated hero. Neutral chips sit on the scaffold color.
  final bool onHero;

  @override
  Widget build(BuildContext context) {
    if (chips.isEmpty) return const SizedBox.shrink();
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: [
        for (final c in chips) _Chip(data: c, onHero: onHero),
      ],
    );
  }
}

class OpsHeroChipData {
  const OpsHeroChipData({
    required this.label,
    this.value,
    this.icon,
    this.emphasized = false,
  });

  final String label;
  final String? value;
  final IconData? icon;
  final bool emphasized;
}

class _Chip extends StatelessWidget {
  const _Chip({required this.data, required this.onHero});

  final OpsHeroChipData data;
  final bool onHero;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final fg = onHero
        ? (dark ? Colors.white : AppColors.textPrimary)
        : cs.onSurface;
    return GlassSurface(
      sigma: 8,
      borderRadius: BorderRadius.circular(AppRadius.pill),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (data.icon != null) ...[
            Icon(data.icon, size: 16, color: fg.withValues(alpha: 0.95)),
            const SizedBox(width: 6),
          ],
          Text(
            data.value != null ? '${data.label}  ${data.value}' : data.label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: fg,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.2,
                ),
          ),
        ],
      ),
    );
  }
}

/// Soft deep-accent → solid accent backdrop for custom scaffolds (dashboard/auth).
class AtmosphereBackdrop extends StatelessWidget {
  const AtmosphereBackdrop({
    super.key,
    required this.accent,
    required this.child,
  });

  final Color accent;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final atm = ModuleAtmosphere(
      kind: ModuleKind.utility,
      accent: accent,
      allCaps: true,
    );
    return DecoratedBox(
      decoration: atm.heroDecoration(brightness),
      child: Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(gradient: atm.glow(brightness)),
          ),
          child,
        ],
      ),
    );
  }
}
