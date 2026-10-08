import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:motion/motion.dart';

import '../../core/theme/design_tokens.dart';

/// Gentle gyroscope tilt from the motion 2.0.2 package.
/// On desktop, the same widget follows the pointer.
class GyroTilt extends StatefulWidget {
  const GyroTilt({
    super.key,
    required this.child,
    this.borderRadius,
    this.glare = false,
  });

  final Widget child;
  final BorderRadius? borderRadius;
  final bool glare;

  @override
  State<GyroTilt> createState() => _GyroTiltState();
}

class _GyroTiltState extends State<GyroTilt> {
  final MotionController _controller = MotionController(
    damping: 0.28,
    maxAngle: 0.1,
  );

  @override
  Widget build(BuildContext context) {
    return Motion.only(
      controller: _controller,
      borderRadius: widget.borderRadius,
      filterQuality: FilterQuality.medium,
      glare: widget.glare ? const GlareConfiguration(maxOpacity: 0.16) : null,
      child: widget.child,
    );
  }
}

/// Fade + slight upward slide for content that just loaded.
class FadeSlideIn extends StatefulWidget {
  const FadeSlideIn({
    super.key,
    required this.child,
    this.duration = AppMotion.normal,
    this.delay = Duration.zero,
    this.offset = const Offset(0, 0.08),
    this.curve = AppMotion.standard,
  });

  final Widget child;
  final Duration duration;
  final Duration delay;
  final Offset offset;
  final Curve curve;

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<Offset> _slide;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
    final curved = CurvedAnimation(parent: _controller, curve: widget.curve);
    _opacity = curved;
    _slide = Tween<Offset>(begin: widget.offset, end: Offset.zero).animate(curved);
    _scale = Tween<double>(begin: 0.96, end: 1).animate(curved);
    if (widget.delay == Duration.zero) {
      _controller.forward();
    } else {
      Future<void>.delayed(widget.delay, () {
        if (mounted) _controller.forward();
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _opacity,
      child: SlideTransition(
        position: _slide,
        child: ScaleTransition(scale: _scale, child: widget.child),
      ),
    );
  }
}

/// Staggered entrance for list rows (index-based delay).
class StaggeredFadeSlide extends StatelessWidget {
  const StaggeredFadeSlide({
    super.key,
    required this.index,
    required this.child,
    this.maxStagger = 8,
    this.baseDelay = const Duration(milliseconds: 46),
  });

  final int index;
  final Widget child;
  final int maxStagger;
  final Duration baseDelay;

  @override
  Widget build(BuildContext context) {
    final i = index.clamp(0, maxStagger);
    return FadeSlideIn(
      delay: baseDelay * i,
      duration: AppMotion.slow,
      child: child,
    );
  }
}

/// Subtle press scale for tappable cards / tiles.
class PressableScale extends StatefulWidget {
  const PressableScale({
    super.key,
    required this.child,
    this.onTap,
    this.enabled = true,
    this.minScale = 0.96,
    this.haptic = true,
  });

  final Widget child;
  final VoidCallback? onTap;
  final bool enabled;
  final double minScale;
  final bool haptic;

  @override
  State<PressableScale> createState() => _PressableScaleState();
}

class _PressableScaleState extends State<PressableScale>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: AppMotion.fast,
      reverseDuration: AppMotion.normal,
    );
    _scale = Tween<double>(begin: 1, end: widget.minScale).animate(
      CurvedAnimation(
        parent: _controller,
        curve: Curves.easeOut,
        reverseCurve: AppMotion.standard,
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _down(PointerDownEvent _) {
    if (!widget.enabled || widget.onTap == null) return;
    _controller.forward();
  }

  void _up(PointerUpEvent _) {
    _controller.reverse();
  }

  void _cancel(PointerCancelEvent _) {
    _controller.reverse();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.onTap == null || !widget.enabled) {
      return widget.child;
    }

    return Listener(
      onPointerDown: _down,
      onPointerUp: _up,
      onPointerCancel: _cancel,
      child: ScaleTransition(
        scale: _scale,
        child: widget.child,
      ),
    );
  }
}

/// Animated switch between tab / segment children with fade+slide.
class AppAnimatedSwitcher extends StatelessWidget {
  const AppAnimatedSwitcher({
    super.key,
    required this.child,
    this.duration = AppMotion.normal,
  });

  final Widget child;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: duration,
      switchInCurve: AppMotion.standard,
      switchOutCurve: AppMotion.standard.flipped,
      transitionBuilder: (child, animation) {
        final offset = Tween<Offset>(
          begin: const Offset(0, 0.06),
          end: Offset.zero,
        ).animate(animation);
        final scale = Tween<double>(begin: 0.97, end: 1).animate(animation);
        return FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: offset,
            child: ScaleTransition(scale: scale, child: child),
          ),
        );
      },
      child: child,
    );
  }
}

/// Light selection haptic + optional scale for nav destinations.
void appSelectionHaptic() {
  HapticFeedback.selectionClick();
}

/// Kept so page shells can wrap content. No longer ticks a frame clock.
class LiveMotion extends StatelessWidget {
  const LiveMotion({super.key, required this.child});

  final Widget child;

  static Animation<double>? maybeOf(BuildContext context) => null;

  @override
  Widget build(BuildContext context) => child;
}

/// A thin track with a bright segment that keeps traveling.
class LiveHighlighter extends StatelessWidget {
  const LiveHighlighter({
    super.key,
    required this.color,
    this.height = 2.5,
  });

  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) {
    final travel = LiveMotion.maybeOf(context);
    return SizedBox(
      height: height,
      width: double.infinity,
      child: travel == null
          ? DecoratedBox(
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.9),
                borderRadius: BorderRadius.circular(99),
              ),
            )
          : AnimatedBuilder(
              animation: travel,
              builder: (context, _) {
                return CustomPaint(
                  painter: _LiveLinePainter(t: travel.value, color: color),
                );
              },
            ),
    );
  }
}

class _LiveLinePainter extends CustomPainter {
  _LiveLinePainter({required this.t, required this.color});

  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final track = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(size.height),
    );
    canvas.drawRRect(
      track,
      Paint()..color = color.withValues(alpha: 0.28),
    );
    final band = (size.width * 0.42).clamp(22.0, 160.0);
    final x = -band + (size.width + band) * t;
    canvas.save();
    canvas.clipRRect(track);
    final rect = Rect.fromLTWH(x, 0, band, size.height);
    final shader = LinearGradient(
      colors: [
        color.withValues(alpha: 0),
        color.withValues(alpha: 0.35),
        Colors.white.withValues(alpha: 0.95),
        color,
        color.withValues(alpha: 0),
      ],
      stops: const [0, 0.22, 0.5, 0.74, 1],
    ).createShader(rect);
    canvas.drawRect(rect, Paint()..shader = shader);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_LiveLinePainter oldDelegate) =>
      oldDelegate.t != t || oldDelegate.color != color;
}
