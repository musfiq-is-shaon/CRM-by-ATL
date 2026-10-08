import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'design_tokens.dart';

/// Purpose-driven module identity. Shared Ops geometry; unique atmosphere.
enum ModuleKind {
  dashboard,
  sales,
  expenses,
  tasks,
  contacts,
  companies,
  leave,
  attendance,
  lunch,
  shifts,
  admin,
  settings,
  utility,
  auth,
}

/// Soft hero atmosphere: deep tinted accent → solid module color (not neon black→bright).
@immutable
class ModuleAtmosphere {
  const ModuleAtmosphere({
    required this.kind,
    required this.accent,
    required this.allCaps,
    this.heroMinHeight = AppSizes.moduleHeroMinHeight,
  });

  final ModuleKind kind;
  final Color accent;
  final bool allCaps;
  final double heroMinHeight;

  /// Contrast against the solid accent stop (where title sits).
  Color get onHero => AppColors.onAccent(accent);

  /// Deepened accent for the top of the hero (reads as atmosphere, not a black slab).
  Color get deepAccent {
    return Color.alphaBlend(
      AppColors.pitchBlack.withValues(alpha: 0.42),
      accent,
    );
  }

  /// Vertical: deep tint → solid accent. Keeps brand color dominant and readable.
  LinearGradient gradient(Brightness brightness) {
    final top = brightness == Brightness.dark
        ? deepAccent
        : Color.alphaBlend(
            AppColors.charcoal.withValues(alpha: 0.28),
            accent,
          );
    return LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [top, accent],
      stops: const [0.0, 0.72],
    );
  }

  /// Very soft highlight — identity without glow kitsch.
  RadialGradient glow(Brightness brightness) {
    final alpha = brightness == Brightness.dark ? 0.08 : 0.06;
    return RadialGradient(
      center: const Alignment(0.9, -0.35),
      radius: 0.9,
      colors: [
        Colors.white.withValues(alpha: alpha),
        Colors.transparent,
      ],
    );
  }

  BoxDecoration heroDecoration(Brightness brightness) {
    return BoxDecoration(gradient: gradient(brightness));
  }

  /// More-page grey in light mode, premium charcoal in dark mode.
  static List<Color> wash(ModuleKind kind, Brightness brightness) {
    final _ = kind;
    if (brightness == Brightness.dark) {
      return const [
        AppColors.matteDark,
        Color(0xFF1C1A17),
        Color(0xFF100F0D),
      ];
    }
    return const [
      AppColors.matteLight,
      Color(0xFFF7F5F8),
      Color(0xFFD9D3E2),
    ];
  }

  /// Label ink that stays readable on the cream or charcoal page.
  static Color pageInk(ModuleKind kind, Brightness brightness) {
    final _ = kind;
    return brightness == Brightness.dark
        ? AppColors.darkTextPrimary
        : AppColors.textPrimary;
  }

  /// Signature color for icons and the header mark. Independent of the user accent.
  static Color signature(ModuleKind kind) {
    return switch (kind) {
      ModuleKind.dashboard => const Color(0xFF3B82F6),
      ModuleKind.sales || ModuleKind.auth => const Color(0xFFFF6B5B),
      ModuleKind.expenses => const Color(0xFFF5C84C),
      ModuleKind.tasks => const Color(0xFF8B6CFF),
      ModuleKind.contacts => const Color(0xFF22D3EE),
      ModuleKind.companies => const Color(0xFF818CF8),
      ModuleKind.leave => const Color(0xFF3DDC97),
      ModuleKind.attendance => const Color(0xFF4ADE80),
      ModuleKind.lunch => const Color(0xFFFF8A4A),
      ModuleKind.shifts => const Color(0xFF7BA3C4),
      ModuleKind.admin => const Color(0xFFFF4D94),
      ModuleKind.settings || ModuleKind.utility => const Color(0xFFB0A8C4),
    };
  }

  static ModuleAtmosphere of(ModuleKind kind, {ColorScheme? scheme}) {
    final mark = signature(kind);
    final _ = scheme;
    switch (kind) {
      case ModuleKind.dashboard:
        return ModuleAtmosphere(
          kind: kind,
          accent: mark,
          allCaps: true,
          heroMinHeight: 200,
        );
      case ModuleKind.sales:
      case ModuleKind.expenses:
      case ModuleKind.tasks:
      case ModuleKind.admin:
        return ModuleAtmosphere(kind: kind, accent: mark, allCaps: true);
      case ModuleKind.contacts:
      case ModuleKind.companies:
        return ModuleAtmosphere(kind: kind, accent: mark, allCaps: true);
      case ModuleKind.leave:
        return ModuleAtmosphere(
          kind: kind,
          accent: mark,
          allCaps: false,
          heroMinHeight: 168,
        );
      case ModuleKind.attendance:
        return ModuleAtmosphere(
          kind: kind,
          accent: mark,
          allCaps: true,
          heroMinHeight: 200,
        );
      case ModuleKind.lunch:
        return ModuleAtmosphere(
          kind: kind,
          accent: mark,
          allCaps: false,
          heroMinHeight: 168,
        );
      case ModuleKind.shifts:
        return ModuleAtmosphere(kind: kind, accent: mark, allCaps: true);
      case ModuleKind.settings:
        return ModuleAtmosphere(
          kind: kind,
          accent: mark,
          allCaps: true,
          heroMinHeight: 140,
        );
      case ModuleKind.utility:
        return ModuleAtmosphere(kind: kind, accent: mark, allCaps: true);
      case ModuleKind.auth:
        return ModuleAtmosphere(
          kind: kind,
          accent: mark,
          allCaps: false,
          heroMinHeight: 220,
        );
    }
  }
}

/// Lets cards pick up the page they are on.
class ModuleScope extends InheritedWidget {
  const ModuleScope({super.key, required this.kind, required super.child});

  final ModuleKind kind;

  static ModuleKind of(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<ModuleScope>()?.kind ??
        ModuleKind.utility;
  }

  @override
  bool updateShouldNotify(ModuleScope oldWidget) => kind != oldWidget.kind;
}
