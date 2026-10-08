import 'dart:ui';

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import 'app_motion.dart';

/// Opening: a color field rises, the mark and name sit on it, then the field
/// floods the screen and opens into the app.
class CinematicLaunch extends StatefulWidget {
  const CinematicLaunch({super.key, required this.onFinished});

  final VoidCallback onFinished;

  @override
  State<CinematicLaunch> createState() => _CinematicLaunchState();
}

class _CinematicLaunchState extends State<CinematicLaunch>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3000),
    );
    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed && !_finished) {
        _finished = true;
        widget.onFinished();
      }
    });
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  double _span(double start, double end) {
    final t = _controller.value;
    if (t <= start) return 0;
    if (t >= end) return 1;
    return Curves.easeInOutCubic.transform((t - start) / (end - start));
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFF071018),
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final rise = _span(0.04, 0.34);
          final mark = _span(0.16, 0.4);
          final title = _span(0.3, 0.55);
          final exit = _span(0.72, 1);
          final sheet = (0.58 * rise) + (exit * 0.62);
          final hold = (1 - exit).clamp(0.0, 1.0);
          final sheetColor = Color.lerp(
            const Color(0xFF1D4ED8),
            const Color(0xFFF4F7FF),
            exit,
          )!;
          final sheetDeep = Color.lerp(
            const Color(0xFF0B1C4A),
            const Color(0xFFD9E6FF),
            exit,
          )!;

          return LayoutBuilder(
            builder: (context, constraints) {
              final h = constraints.maxHeight;
              return Stack(
                fit: StackFit.expand,
                children: [
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: Container(
                      height: h * sheet.clamp(0.0, 1.15),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(exit > 0.4 ? 0 : 48),
                        ),
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [sheetColor, sheetDeep],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 32,
                    right: 32,
                    top: h * 0.46,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        GyroTilt(
                          borderRadius: BorderRadius.circular(28),
                          child: Opacity(
                            opacity: (mark * hold).clamp(0, 1),
                            child: ImageFiltered(
                              imageFilter: ImageFilter.blur(
                                sigmaX: exit * 14,
                                sigmaY: exit * 14,
                              ),
                              child: Transform.scale(
                                scale: 0.92 + (0.08 * mark) + (exit * 0.4),
                                alignment: Alignment.centerLeft,
                                child: Container(
                                  width: 88,
                                  height: 88,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(26),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.white.withValues(
                                          alpha: 0.18 * mark,
                                        ),
                                        blurRadius: 24,
                                      ),
                                    ],
                                  ),
                                  clipBehavior: Clip.antiAlias,
                                  child: Image.asset(
                                    'assets/app_icon_dark.png',
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) => const Icon(
                                      Icons.change_history_rounded,
                                      color: Colors.white,
                                      size: 40,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 28),
                        Opacity(
                          opacity: (title * hold).clamp(0, 1),
                          child: Transform.translate(
                            offset: Offset(0, (1 - title) * 18),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    'CRM',
                                    maxLines: 1,
                                    softWrap: false,
                                    style: uiTextStyle(
                                      color: Colors.white,
                                      fontSize: 56,
                                      fontWeight: FontWeight.w500,
                                      letterSpacing: -0.8,
                                      height: 0.92,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  'Apptriangle Limited',
                                  maxLines: 1,
                                  softWrap: false,
                                  style: uiTextStyle(
                                    color: const Color(0xE6FFFFFF),
                                    fontSize: 16,
                                    fontWeight: FontWeight.w500,
                                    letterSpacing: 0.2,
                                    height: 1,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}
