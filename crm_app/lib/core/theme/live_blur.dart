import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Android skips live blurs. Each [BackdropFilter] snapshots the page behind
/// it, and that is the main scroll and swipe cost on Android GPUs.
bool get androidSkipsLiveBlur =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

/// Blurs [child] over whatever is behind it, except on Android.
Widget liveBlur({required double sigma, required Widget child}) {
  if (androidSkipsLiveBlur || sigma <= 0) return child;
  return BackdropFilter(
    filter: ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
    child: child,
  );
}

/// Frost behind a modal. Always on, including Android.
Widget modalBlur({required double sigma, required Widget child}) {
  if (sigma <= 0) return child;
  return BackdropFilter(
    filter: ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
    child: child,
  );
}
