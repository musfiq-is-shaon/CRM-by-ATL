import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/live_blur.dart';
import '../../core/theme/module_atmosphere.dart';
import 'app_motion.dart';

export '../../core/theme/module_atmosphere.dart' show ModuleKind, ModuleScope;

/// Full-screen gradient field. [colors] is a deep → bright wash.
class MatteBackdrop extends StatelessWidget {
  const MatteBackdrop({super.key, required this.child, this.colors});

  final Widget child;
  final List<Color>? colors;

  /// Darkest stop, used where a single opaque color is required.
  static Color base(BuildContext context) {
    return (colorsFor(context)).first;
  }

  static List<Color> colorsFor(
    BuildContext context, [
    ModuleKind kind = ModuleKind.dashboard,
  ]) {
    return ModuleAtmosphere.wash(kind, Theme.of(context).brightness);
  }

  @override
  Widget build(BuildContext context) {
    final wash = colors ?? colorsFor(context);
    final glow = wash.length > 1 ? wash[1] : wash.first;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: wash,
        ),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(0, -0.55),
            radius: 1.05,
            colors: [
              glow.withValues(alpha: 0.72),
              glow.withValues(alpha: 0.28),
              const Color(0x00000000),
            ],
            stops: const [0.0, 0.4, 1],
          ),
        ),
        child: LiveMotion(child: child),
      ),
    );
  }
}

/// Shows the header-edge frost only after the list has moved.
class ScrollEdgeBlur extends StatefulWidget {
  const ScrollEdgeBlur({super.key, required this.child, this.height = 28});

  final Widget child;
  final double height;

  @override
  State<ScrollEdgeBlur> createState() => _ScrollEdgeBlurState();
}

class _ScrollEdgeBlurState extends State<ScrollEdgeBlur> {
  bool _show = false;

  bool _onScroll(ScrollNotification notification) {
    if (notification.metrics.axis != Axis.vertical) return false;
    final show = notification.metrics.pixels > 12;
    if (show != _show) setState(() => _show = show);
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollNotification>(
      onNotification: _onScroll,
      child: Stack(
        children: [
          widget.child,
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: IgnorePointer(
              child: AnimatedOpacity(
                opacity: _show ? 1 : 0,
                duration: const Duration(milliseconds: 160),
                child: _show
                    ? ScrollEdgeFrost(height: widget.height)
                    : SizedBox(height: widget.height),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Soft blur where a sticky header cuts the scrolling page.
class ScrollEdgeFrost extends StatelessWidget {
  const ScrollEdgeFrost({super.key, this.height = 28});

  final double height;

  @override
  Widget build(BuildContext context) {
    final wash = ModuleAtmosphere.wash(
      ModuleScope.of(context),
      Theme.of(context).brightness,
    );
    final top = wash.first;
    return IgnorePointer(
      child: SizedBox(
        height: height,
        child: ClipRect(
          child: liveBlur(
            sigma: 14,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    top.withValues(alpha: 0.94),
                    top.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Frosted panel. Blurs whatever gradient sits behind it.
class GlassSurface extends StatelessWidget {
  const GlassSurface({
    super.key,
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(24)),
    this.padding,
    this.sigma = 10,
    this.forceDark = false,
  });

  final Widget child;
  final BorderRadius borderRadius;
  final EdgeInsetsGeometry? padding;
  final double sigma;

  /// Dark frost so light-on-color header actions stay readable in light mode.
  final bool forceDark;

  @override
  Widget build(BuildContext context) {
    final dark = forceDark || Theme.of(context).brightness == Brightness.dark;
    final fill = androidSkipsLiveBlur
        ? (dark ? const Color(0xF2141210) : Colors.white.withValues(alpha: 0.94))
        : (dark
            ? const Color(0xD0141210)
            : Colors.white.withValues(alpha: 0.88));
    final edge = dark
        ? Colors.white.withValues(alpha: 0.28)
        : Colors.white;
    final shine = dark ? 0.14 : 0.55;
    final body = padding == null ? child : Padding(padding: padding!, child: child);

    return ClipRRect(
      borderRadius: borderRadius,
      child: liveBlur(
        sigma: sigma,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: fill,
            borderRadius: borderRadius,
            border: Border.all(color: edge),
          ),
          child: Stack(
            children: [
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: 42,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.white.withValues(alpha: shine),
                          Colors.white.withValues(alpha: 0),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              body,
            ],
          ),
        ),
      ),
    );
  }
}

/// Solid matte panel for scrolling rows. No live blur.
class MattePanel extends StatelessWidget {
  const MattePanel({
    super.key,
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(24)),
    this.padding,
    this.color,
  });

  final Widget child;
  final BorderRadius borderRadius;
  final EdgeInsetsGeometry? padding;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final fill = color ??
        (dark
            ? Colors.white.withValues(alpha: 0.06)
            : Colors.white.withValues(alpha: 0.72));
    final edge = dark
        ? Colors.white.withValues(alpha: 0.10)
        : AppColors.textPrimary.withValues(alpha: 0.06);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: fill,
        borderRadius: borderRadius,
        border: Border.all(color: edge),
      ),
      child: padding == null
          ? child
          : Padding(padding: padding!, child: child),
    );
  }
}
