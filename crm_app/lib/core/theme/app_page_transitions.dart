import 'dart:ui';

import 'package:flutter/material.dart';

import 'design_tokens.dart';

/// Horizontal speed blur: type and background streak, then snap sharp.
abstract final class AppPageTransitions {
  static const PageTransitionsTheme theme = PageTransitionsTheme(
    builders: {
      TargetPlatform.android: AppSharedAxisPageTransitionsBuilder(),
      TargetPlatform.iOS: AppSharedAxisPageTransitionsBuilder(),
      TargetPlatform.macOS: AppSharedAxisPageTransitionsBuilder(),
      TargetPlatform.linux: AppSharedAxisPageTransitionsBuilder(),
      TargetPlatform.windows: AppSharedAxisPageTransitionsBuilder(),
      TargetPlatform.fuchsia: AppSharedAxisPageTransitionsBuilder(),
    },
  );
}

/// Forward navigation: a short speed streak, then a sharp page.
class AppSharedAxisPageTransitionsBuilder extends PageTransitionsBuilder {
  const AppSharedAxisPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return AppSharedAxisTransition(
      animation: animation,
      secondaryAnimation: secondaryAnimation,
      child: child,
    );
  }
}

@visibleForTesting
class AppSharedAxisTransition extends StatelessWidget {
  const AppSharedAxisTransition({
    super.key,
    required this.animation,
    required this.secondaryAnimation,
    required this.child,
  });

  final Animation<double> animation;
  final Animation<double> secondaryAnimation;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([animation, secondaryAnimation]),
      child: child,
      builder: (context, child) {
        final arrive = Curves.easeOutCubic.transform(animation.value);
        final leave = Curves.easeOutCubic.transform(secondaryAnimation.value);
        final incoming = (1 - arrive) * (1 - arrive);
        return SpeedBlur(
          travel: leave * 0.55,
          shift: -0.03 * leave,
          child: SpeedBlur(
            travel: incoming,
            shift: 0.06 * incoming,
            child: child!,
          ),
        );
      },
    );
  }
}

/// Streaks [child] sideways while [travel] is above zero, then paints it sharp.
class SpeedBlur extends StatelessWidget {
  const SpeedBlur({
    super.key,
    required this.travel,
    required this.child,
    this.shift = 0,
  });

  /// 0 is sharp. 1 is a full speed streak.
  final double travel;
  final double shift;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // Keep this parent chain stable. Swapping in the filter only while moving
    // remounts the child and cancels a tab [PageView] animation.
    final streak = travel >= 0.02 || shift.abs() >= 0.002;
    return ImageFiltered(
      enabled: streak,
      imageFilter: ImageFilter.blur(
        sigmaX: streak ? travel * 18 : 0,
        sigmaY: streak ? travel * 0.4 : 0,
        tileMode: TileMode.decal,
      ),
      child: FractionalTranslation(
        translation: Offset(streak ? shift : 0, 0),
        child: child,
      ),
    );
  }
}

/// Typed route so call sites can opt into the same motion explicitly.
class AppPageRoute<T> extends PageRouteBuilder<T> {
  AppPageRoute({
    required WidgetBuilder builder,
    super.settings,
    super.fullscreenDialog = false,
    Duration? duration,
  }) : super(
          opaque: false,
          transitionDuration: duration ?? AppMotion.page,
          reverseTransitionDuration: duration ?? AppMotion.pageReverse,
          pageBuilder: (context, animation, secondaryAnimation) =>
              builder(context),
          transitionsBuilder: (context, animation, secondary, child) {
            final page = AppSharedAxisTransition(
              animation: animation,
              secondaryAnimation: secondary,
              child: child,
            );
            if (fullscreenDialog) return page;
            return _IosEdgeBack(child: page);
          },
        );
}

/// Navigator helpers for consistent push/replace motion.
extension AppNavigatorX on BuildContext {
  Future<T?> pushApp<T extends Object?>(
    Widget page, {
    String? name,
    bool fullscreenDialog = false,
  }) {
    return Navigator.of(this).push<T>(
      AppPageRoute<T>(
        builder: (_) => page,
        fullscreenDialog: fullscreenDialog,
        settings: name != null ? RouteSettings(name: name) : null,
      ),
    );
  }

  Future<T?> pushAppReplacement<T extends Object?, TO extends Object?>(
    Widget page, {
    TO? result,
  }) {
    return Navigator.of(this).pushReplacement<T, TO>(
      AppPageRoute<T>(builder: (_) => page),
      result: result,
    );
  }
}

/// Left-edge swipe pops with the existing reverse transition. Full-screen
/// dialogs skip this and keep their back button.
class _IosEdgeBack extends StatelessWidget {
  const _IosEdgeBack({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        child,
        Positioned(
          left: 0,
          top: 0,
          bottom: 0,
          width: 28,
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onHorizontalDragEnd: (details) {
              final velocity = details.primaryVelocity ?? 0;
              if (velocity > 250) {
                Navigator.of(context).maybePop();
              }
            },
          ),
        ),
      ],
    );
  }
}
