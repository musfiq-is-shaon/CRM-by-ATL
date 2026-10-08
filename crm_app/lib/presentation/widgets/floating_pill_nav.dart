import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/design_tokens.dart';
import 'matte_glass.dart';

class FloatingPillNavItem {
  const FloatingPillNavItem({
    required this.icon,
    required this.selectedIcon,
    required this.label,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
}

/// Floating pill bottom navigation matching the reference boards.
class FloatingPillNav extends StatelessWidget {
  const FloatingPillNav({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onDestinationSelected,
    this.dragging = false,
  });

  final List<FloatingPillNavItem> items;
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final bool dragging;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final n = items.length;
    if (n == 0) return const SizedBox.shrink();

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          0,
          AppSpacing.lg,
          AppSpacing.sm,
        ),
        child: GlassSurface(
          borderRadius: BorderRadius.circular(AppRadius.pill),
          sigma: 8,
          child: SizedBox(
          height: AppSizes.floatingNavHeight,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final cellW = constraints.maxWidth / n;
              final idx = selectedIndex.clamp(0, n - 1);
              return Stack(
                children: [
                  AnimatedPositioned(
                    duration: AppMotion.normal,
                    curve: AppMotion.emphasizedDecel,
                    left: cellW * idx + 6,
                    top: 6,
                    bottom: 6,
                    width: cellW - 12,
                    child: AnimatedContainer(
                      duration: AppMotion.fast,
                      curve: AppMotion.standard,
                      decoration: BoxDecoration(
                        color: dragging
                            ? cs.primary.withValues(alpha: 0.28)
                            : cs.primary
                                .withValues(alpha: isDark ? 0.22 : 0.14),
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                      ),
                    ),
                  ),
                  Row(
                    children: List.generate(n, (i) {
                      final item = items[i];
                      final selected = i == idx;
                      return Expanded(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                          onTap: () {
                            HapticFeedback.selectionClick();
                            onDestinationSelected(i);
                          },
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              AnimatedScale(
                                scale: selected ? 1.08 : 1.0,
                                duration: AppMotion.fast,
                                curve: AppMotion.emphasized,
                                child: AnimatedSwitcher(
                                  duration: AppMotion.fast,
                                  switchInCurve: AppMotion.standard,
                                  switchOutCurve: AppMotion.standard.flipped,
                                  transitionBuilder: (child, anim) {
                                    return FadeTransition(
                                      opacity: anim,
                                      child: ScaleTransition(
                                        scale: Tween<double>(
                                          begin: 0.85,
                                          end: 1,
                                        ).animate(anim),
                                        child: child,
                                      ),
                                    );
                                  },
                                  child: Icon(
                                    selected
                                        ? item.selectedIcon
                                        : item.icon,
                                    key: ValueKey<bool>(selected),
                                    size: 22,
                                    color: selected
                                        ? cs.primary
                                        : cs.onSurface.withValues(
                                            alpha: isDark ? 0.65 : 0.5,
                                          ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 2),
                              AnimatedDefaultTextStyle(
                                duration: AppMotion.fast,
                                curve: AppMotion.standard,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: selected
                                      ? FontWeight.w600
                                      : FontWeight.w500,
                                  color: selected
                                      ? cs.primary
                                      : cs.onSurface.withValues(
                                          alpha: isDark ? 0.7 : 0.55,
                                        ),
                                ),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    item.label,
                                    maxLines: 1,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                  ),
                ],
              );
            },
          ),
          ),
        ),
      ),
    );
  }
}
