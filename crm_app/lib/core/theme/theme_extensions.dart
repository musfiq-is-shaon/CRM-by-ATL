import 'package:flutter/material.dart';

/// The theme mode the user picked. This updates on the toggle, while
/// [Theme.brightness] waits until the theme animation crosses halfway.
class ResolvedTheme extends InheritedWidget {
  const ResolvedTheme({super.key, required this.dark, required super.child});

  final bool dark;

  static bool darkOf(BuildContext context) {
    final resolved = context.dependOnInheritedWidgetOfExactType<ResolvedTheme>();
    if (resolved != null) return resolved.dark;
    return Theme.of(context).brightness == Brightness.dark;
  }

  @override
  bool updateShouldNotify(ResolvedTheme oldWidget) => dark != oldWidget.dark;
}

extension AppThemeContext on BuildContext {
  ColorScheme get colors => Theme.of(this).colorScheme;

  TextTheme get appText => Theme.of(this).textTheme;

  bool get isDark => Theme.of(this).brightness == Brightness.dark;

  /// Dark mode for the mode the user selected, not the in-flight theme fade.
  bool get themeDark => ResolvedTheme.darkOf(this);

  /// Primary brand / accent from ColorScheme (user-configurable).
  Color get primaryColor => colors.primary;

  /// Soft surface for cards on pitch-black scaffold.
  Color get surfaceElevated => colors.surfaceContainerHighest;

  /// Tonal surfaces for accent-colored UI (icons, chips).
  Color get primaryTonal => colors.primaryContainer;
  Color get onPrimaryTonal => colors.onPrimaryContainer;
  Color get secondaryTonal => colors.secondaryContainer;
  Color get onSecondaryTonal => colors.onSecondaryContainer;
}
