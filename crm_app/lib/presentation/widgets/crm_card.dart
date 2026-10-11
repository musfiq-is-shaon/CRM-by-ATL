import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/design_tokens.dart';
import '../../core/theme/module_atmosphere.dart';
import '../../core/theme/theme_extensions.dart';
import 'app_motion.dart';

class CRMCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final VoidCallback? onTap;
  final Color? backgroundColor;
  final double borderRadius;
  final bool hasShadow;
  /// When true, skips the outline for solid accent / filled cards.
  final bool filled;

  /// Soft module tint. Off for form groups.
  final bool moduleChrome;

  /// When set, card ink follows this mode instead of the animating theme.
  final bool? darkOverride;

  const CRMCard({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.onTap,
    this.backgroundColor,
    this.borderRadius = AppRadius.lg,
    this.hasShadow = true,
    this.filled = false,
    this.moduleChrome = true,
    this.darkOverride,
  });

  @override
  Widget build(BuildContext context) {
    final kind = ModuleScope.of(context);
    final dark = darkOverride ??
        (kind == ModuleKind.attendance
            ? context.themeDark
            : context.isDark);
    final cardColor = backgroundColor ??
        (dark
            ? const Color(0xE6101010)
            : Colors.white.withValues(alpha: 0.82));
    final borderColor = dark
        ? Colors.white.withValues(alpha: 0.14)
        : Colors.white.withValues(alpha: 0.55);
    final accent = context.colors.primary;
    final radius = BorderRadius.circular(
      moduleChrome ? 26 : borderRadius,
    );

    final resolvedPad = padding ?? const EdgeInsets.all(AppSpacing.cardPadding);
    final content = Material(
      color: Colors.transparent,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: onTap == null
          ? Padding(padding: resolvedPad, child: child)
          : InkWell(
              onTap: onTap,
              enableFeedback: false,
              borderRadius: radius,
              splashColor: accent.withValues(alpha: 0.08),
              highlightColor: accent.withValues(alpha: 0.04),
              child: Padding(padding: resolvedPad, child: child),
            ),
    );

    final Widget card;
    if (filled || backgroundColor != null) {
      card = Container(
        margin: margin,
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: radius,
          border: filled ? null : Border.all(color: borderColor),
        ),
        child: content,
      );
    } else if (kind == ModuleKind.lunch) {
      final face = LunchCardTone.face(dark);
      final edge = LunchCardTone.edge(dark);
      card = Padding(
        padding: margin ?? EdgeInsets.zero,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: face,
            borderRadius: radius,
            border: Border.all(color: edge),
            boxShadow: hasShadow
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: dark ? 0.35 : 0.08,
                      ),
                      blurRadius: 14,
                      offset: const Offset(0, 6),
                    ),
                  ]
                : null,
          ),
          child: content,
        ),
      );
    } else if (kind == ModuleKind.attendance) {
      final face = AttendanceCardTone.face(dark);
      final edge = AttendanceCardTone.edge(dark);
      card = Padding(
        padding: margin ?? EdgeInsets.zero,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: face,
            borderRadius: radius,
            border: Border.all(color: edge),
            boxShadow: hasShadow
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: dark ? 0.35 : 0.08,
                      ),
                      blurRadius: 14,
                      offset: const Offset(0, 6),
                    ),
                  ]
                : null,
          ),
          child: content,
        ),
      );
    } else if (kind == ModuleKind.dashboard) {
      final face = DashboardCardTone.face(dark);
      final edge = dark
          ? const Color(0xFF3D527F)
          : const Color(0xFFD5E2F7);
      card = Padding(
        padding: margin ?? EdgeInsets.zero,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: face,
            borderRadius: radius,
            border: Border.all(color: edge),
            boxShadow: hasShadow
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: dark ? 0.35 : 0.08,
                      ),
                      blurRadius: 14,
                      offset: const Offset(0, 6),
                    ),
                  ]
                : null,
          ),
          child: content,
        ),
      );
    } else {
      final face = ModuleCardFace.face(kind, dark);
      final edge = ModuleCardFace.edge(kind, dark);
      card = Padding(
        padding: margin ?? EdgeInsets.zero,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: face,
            borderRadius: radius,
            border: Border.all(color: edge),
            boxShadow: hasShadow
                ? [
                    BoxShadow(
                      color: face.withValues(alpha: dark ? 0.35 : 0.08),
                      blurRadius: 14,
                      offset: const Offset(0, 6),
                    ),
                  ]
                : null,
          ),
          child: content,
        ),
      );
    }

    if (onTap == null) return card;
    return PressableScale(onTap: onTap, child: card);
  }
}

/// Readable ink for cards on the dashboard wash.
abstract final class DashboardCardTone {
  static Color title(bool dark) => ModuleCardFace.title(dark);

  static Color subtitle(bool dark) => ModuleCardFace.subtitle(dark);

  static Color face(bool dark) => dark
      ? ModuleCardFace.face(ModuleKind.dashboard, dark)
      : const Color(0xFFFFFFFF);

  static Color iconWell(bool dark) =>
      dark ? const Color(0xFF243356) : const Color(0xFFEFE6D8);

  static Color icon(bool dark) =>
      dark ? Colors.white : const Color(0xFF2F6FED);
}

/// Readable ink for cards on the attendance wash.
abstract final class AttendanceCardTone {
  static Color title(bool dark) => ModuleCardFace.title(dark);

  static Color subtitle(bool dark) => ModuleCardFace.subtitle(dark);

  static Color face(bool dark) =>
      ModuleCardFace.face(ModuleKind.attendance, dark);

  static Color edge(bool dark) =>
      ModuleCardFace.edge(ModuleKind.attendance, dark);

  static Color well(bool dark) =>
      ModuleCardFace.fieldFill(ModuleKind.attendance, dark);

  static Color present(bool dark) =>
      dark ? const Color(0xFF86EFAC) : const Color(0xFF15803D);

  static Color lateTone(bool dark) =>
      dark ? const Color(0xFFFBBF24) : const Color(0xFFB45309);

  static Color absent(bool dark) =>
      dark ? const Color(0xFFFCA5A5) : const Color(0xFFB91C1C);
}

/// Readable ink for cards on the lunch wash.
abstract final class LunchCardTone {
  static Color title(bool dark) => ModuleCardFace.title(dark);

  static Color subtitle(bool dark) => ModuleCardFace.subtitle(dark);

  static Color face(bool dark) => ModuleCardFace.face(ModuleKind.lunch, dark);

  static Color edge(bool dark) => ModuleCardFace.edge(ModuleKind.lunch, dark);

  static Color well(bool dark) =>
      ModuleCardFace.fieldFill(ModuleKind.lunch, dark);
}

/// Solid card face for every module that still used the washed gradient.
abstract final class ModuleCardFace {
  /// Deep module hue in dark mode. A signature blend on charcoal reads muddy,
  /// especially violet tasks. Sales stays blue so deal cards are not red.
  static Color face(ModuleKind kind, bool dark) {
    if (!dark) return AppColors.card;
    return switch (kind) {
      ModuleKind.sales => const Color(0xFF1A2E4A),
      ModuleKind.auth => const Color(0xFF4A221E),
      ModuleKind.expenses => const Color(0xFF3A3016),
      ModuleKind.tasks => const Color(0xFF2C2458),
      ModuleKind.contacts => const Color(0xFF143C44),
      ModuleKind.companies => const Color(0xFF262252),
      ModuleKind.leave => const Color(0xFF143E30),
      ModuleKind.shifts => const Color(0xFF1A3344),
      ModuleKind.admin => const Color(0xFF4A1832),
      ModuleKind.dashboard => const Color(0xFF1A2748),
      ModuleKind.attendance => const Color(0xFF163528),
      ModuleKind.lunch => const Color(0xFF3A2418),
      ModuleKind.settings || ModuleKind.utility => const Color(0xFF2A2632),
    };
  }

  static Color title(bool dark) =>
      dark ? const Color(0xFFFFFBF5) : AppColors.textPrimary;

  static Color subtitle(bool dark) =>
      dark ? const Color(0xFFE7E0D4) : AppColors.textSecondary;

  /// Field well sitting on [face].
  static Color fieldFill(ModuleKind kind, bool dark) {
    if (!dark) return const Color(0xFFEFE6D8);
    return switch (kind) {
      ModuleKind.sales => const Color(0xFF102033),
      ModuleKind.auth => const Color(0xFF2E1412),
      ModuleKind.expenses => const Color(0xFF241E0C),
      ModuleKind.tasks => const Color(0xFF1A1638),
      ModuleKind.contacts => const Color(0xFF0C282C),
      ModuleKind.companies => const Color(0xFF161438),
      ModuleKind.leave => const Color(0xFF0C281C),
      ModuleKind.shifts => const Color(0xFF102030),
      ModuleKind.admin => const Color(0xFF2E1020),
      ModuleKind.dashboard => const Color(0xFF101A32),
      ModuleKind.attendance => const Color(0xFF0E241C),
      ModuleKind.lunch => const Color(0xFF24160E),
      ModuleKind.settings || ModuleKind.utility => const Color(0xFF1A1820),
    };
  }

  /// Module color for icons, focus, and the save action.
  /// Deep on cream so it stays readable; lighter on charcoal so it still glows.
  static Color mark(ModuleKind kind, bool dark) {
    if (!dark) {
      return switch (kind) {
        ModuleKind.sales => const Color(0xFF1D4E89),
        ModuleKind.auth => const Color(0xFFD94A3C),
        ModuleKind.expenses => const Color(0xFF8A6200),
        ModuleKind.tasks => const Color(0xFF6D4AE0),
        ModuleKind.contacts => const Color(0xFF0C7A94),
        ModuleKind.companies => const Color(0xFF4F46E5),
        ModuleKind.leave => const Color(0xFF0E8A4C),
        ModuleKind.shifts => const Color(0xFF3A6D90),
        ModuleKind.admin => const Color(0xFFD12B78),
        ModuleKind.dashboard => const Color(0xFF2563EB),
        ModuleKind.attendance => const Color(0xFF15803D),
        ModuleKind.lunch => const Color(0xFFC2410C),
        ModuleKind.settings || ModuleKind.utility => const Color(0xFF6E675F),
      };
    }
    return switch (kind) {
      ModuleKind.sales => const Color(0xFF9CC4F5),
      ModuleKind.auth => const Color(0xFFFFB4A8),
      ModuleKind.expenses => const Color(0xFFF5C84C),
      ModuleKind.tasks => const Color(0xFFC4B5FD),
      ModuleKind.contacts => const Color(0xFF67E8F9),
      ModuleKind.companies => const Color(0xFFA5B4FC),
      ModuleKind.leave => const Color(0xFF86EFAC),
      ModuleKind.shifts => const Color(0xFF7DD3FC),
      ModuleKind.admin => const Color(0xFFF9A8D4),
      ModuleKind.dashboard => const Color(0xFF93C5FD),
      ModuleKind.attendance => const Color(0xFF86EFAC),
      ModuleKind.lunch => const Color(0xFFFDBA74),
      ModuleKind.settings || ModuleKind.utility => const Color(0xFFE7E2DA),
    };
  }

  static Color edge(ModuleKind kind, bool dark) {
    if (!dark) return AppColors.border;
    return switch (kind) {
      ModuleKind.sales => const Color(0xFF3D6294),
      ModuleKind.auth => const Color(0xFF8A4A42),
      ModuleKind.expenses => const Color(0xFF7A6840),
      ModuleKind.tasks => const Color(0xFF5C4C98),
      ModuleKind.contacts => const Color(0xFF3A6E78),
      ModuleKind.companies => const Color(0xFF4E4890),
      ModuleKind.leave => const Color(0xFF3A7058),
      ModuleKind.shifts => const Color(0xFF3E5E78),
      ModuleKind.admin => const Color(0xFF8A4068),
      ModuleKind.dashboard => const Color(0xFF3D527F),
      ModuleKind.attendance => const Color(0xFF3A6A52),
      ModuleKind.lunch => const Color(0xFF7A5040),
      ModuleKind.settings || ModuleKind.utility => const Color(0xFF4A4558),
    };
  }
}

/// Ink for task cards. Cool, so it stays clear on the violet face.
abstract final class TaskCardInk {
  static Color title(bool dark) =>
      dark ? const Color(0xFFF7F4FF) : const Color(0xFF1A1528);

  static Color body(bool dark) =>
      dark ? const Color(0xFFE6DFF8) : const Color(0xFF3C3458);

  static Color meta(bool dark) =>
      dark ? const Color(0xFFCFC6E8) : const Color(0xFF5A5270);
}

