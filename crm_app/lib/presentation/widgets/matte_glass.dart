import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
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
        child: Stack(
          fit: StackFit.expand,
          children: [
            const IgnorePointer(
              child: RepaintBoundary(child: _GrainOverlay()),
            ),
            LiveMotion(child: child),
          ],
        ),
      ),
    );
  }
}

class _GrainOverlay extends StatelessWidget {
  const _GrainOverlay();

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return CustomPaint(
      painter: _GrainPainter(
        tint: dark
            ? Colors.white.withValues(alpha: 0.22)
            : const Color(0xFF8B849C).withValues(alpha: 0.42),
      ),
      child: const SizedBox.expand(),
    );
  }
}

class _GrainPainter extends CustomPainter {
  _GrainPainter({required this.tint});

  final Color tint;

  static ui.Picture? _tile;

  static ui.Picture _grainTile() {
    const side = 128.0;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final random = math.Random(42);
    final paint = Paint();
    for (var i = 0; i < 1400; i++) {
      final alpha = 0.15 + random.nextDouble() * 0.85;
      paint.color = Colors.white.withValues(alpha: alpha);
      final s = random.nextBool() ? 1.0 : 1.4;
      canvas.drawRect(
        Rect.fromLTWH(
          random.nextDouble() * side,
          random.nextDouble() * side,
          s,
          s,
        ),
        paint,
      );
    }
    return recorder.endRecording();
  }

  @override
  void paint(Canvas canvas, Size size) {
    _tile ??= _grainTile();
    final tile = _tile!;
    canvas.saveLayer(
      Offset.zero & size,
      Paint()
        ..color = tint
        ..blendMode = BlendMode.softLight,
    );
    const side = 128.0;
    for (var y = 0.0; y < size.height; y += side) {
      for (var x = 0.0; x < size.width; x += side) {
        canvas.save();
        canvas.translate(x, y);
        canvas.drawPicture(tile);
        canvas.restore();
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _GrainPainter oldDelegate) =>
      oldDelegate.tint != tint;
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
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14),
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
    final fill = dark
        ? const Color(0xD0141210)
        : Colors.white.withValues(alpha: 0.88);
    final edge = dark
        ? Colors.white.withValues(alpha: 0.28)
        : Colors.white;
    final shine = dark ? 0.14 : 0.55;
    final body = padding == null ? child : Padding(padding: padding!, child: child);

    return ClipRRect(
      borderRadius: borderRadius,
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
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
