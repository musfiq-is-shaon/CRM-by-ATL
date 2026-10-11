import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/design_tokens.dart';
import '../../core/theme/live_blur.dart';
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

/// Bottom gap under the floating pill. A short inset stays whole; a taller one tucks 16px under the bar.
double shellNavBottomInset(double homeInset) {
  return homeInset <= 16 ? homeInset : homeInset - 16;
}

/// Distance from the screen bottom to the top of the floating pill.
double shellNavTop(BuildContext context) {
  final homeInset = MediaQuery.viewPaddingOf(context).bottom;
  return shellNavBottomInset(homeInset) + AppSizes.floatingNavHeight;
}

/// Lift for a shell-tab plus button so it sits 12px above the pill.
///
/// The scaffold already places the button 16px above [MediaQuery.padding].
double shellFabLift(BuildContext context) {
  const fabMargin = 16.0;
  const gap = 12.0;
  final scaffoldInset = MediaQuery.paddingOf(context).bottom;
  final lift = shellNavTop(context) + gap - scaffoldInset - fabMargin;
  return lift < 0 ? 0 : lift;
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

    final bottom = shellNavBottomInset(MediaQuery.viewPaddingOf(context).bottom);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        bottom,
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
                    left: cellW * idx + 2,
                    top: 4,
                    bottom: 4,
                    width: cellW - 4,
                    child: _NavGlassHighlight(
                      dark: isDark,
                      dragging: dragging,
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
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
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
    );
  }
}

class _NavGlassHighlight extends StatelessWidget {
  const _NavGlassHighlight({required this.dark, required this.dragging});

  final bool dark;
  final bool dragging;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadius.pill);
    return ClipRRect(
      borderRadius: radius,
      child: liveBlur(
        sigma: dragging ? 28 : 24,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: radius,
            color: Colors.white.withValues(alpha: dark ? 0.06 : 0.10),
            border: Border.all(
              color: Colors.white.withValues(alpha: dark ? 0.20 : 0.40),
            ),
          ),
        ),
      ),
    );
  }
}
