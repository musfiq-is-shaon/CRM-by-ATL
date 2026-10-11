import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/design_tokens.dart';
import '../../../core/theme/module_atmosphere.dart';
import '../floating_pill_nav.dart';
import '../matte_glass.dart';
import 'ops_circular_fab.dart';
import 'ops_hero_header.dart';

/// True when this page was opened on top of another page.
///
/// [Navigator.canPop] is true for every page in the stack, including the tabs
/// kept alive under Settings. An accent change rebuilds those tabs while
/// Settings is still open, so they would grow a back button and keep it.
bool opsPageWasPushed(BuildContext context) {
  final route = ModalRoute.of(context);
  if (route == null) return false;
  return !route.isFirst;
}

/// Matte page with a glass masthead. The body paints to the bottom edge.
class OpsModuleScaffold extends StatelessWidget {
  const OpsModuleScaffold({
    super.key,
    required this.title,
    required this.body,
    this.subtitle,
    this.titleBeside,
    this.titleUnder,
    this.atmosphere,
    this.heroColor,
    this.heroTrailing,
    this.heroLeading,
    this.heroBottom,
    this.heroMinHeight,
    this.allCaps,
    this.floatingActionButton,
    this.onFabPressed,
    this.fabTooltip,
    this.fabHeroTag,
    this.bottomNavigationBar,
    this.overlap = 0,
    this.bodyPadding,
    this.resizeToAvoidBottomInset = true,
    this.animateBody = true,
    this.blurScrollEdge = false,
  });

  final String title;
  final String? subtitle;
  final Widget? titleBeside;

  /// Sits on the line under [title], beside [heroTrailing].
  final Widget? titleUnder;

  /// Kept so call sites can still name a module. It tints icons, not the page.
  final ModuleKind? atmosphere;

  /// Legacy flat accent. Ignored as a page fill.
  final Color? heroColor;
  final Widget? heroTrailing;
  final Widget? heroLeading;
  final Widget? heroBottom;
  final double? heroMinHeight;
  final bool? allCaps;
  final Widget body;
  final Widget? floatingActionButton;
  final VoidCallback? onFabPressed;
  final String? fabTooltip;
  final Object? fabHeroTag;
  final Widget? bottomNavigationBar;
  final double overlap;
  final EdgeInsetsGeometry? bodyPadding;
  final bool resizeToAvoidBottomInset;
  final bool animateBody;

  /// Frost the top of the scrolling body where it meets the sticky header.
  final bool blurScrollEdge;

  @override
  Widget build(BuildContext context) {
    final kind = atmosphere ?? ModuleKind.utility;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final wash = ModuleAtmosphere.wash(kind, Theme.of(context).brightness);
    final cs = Theme.of(context).colorScheme;
    final onHero = dark ? Colors.white : AppColors.textPrimary;
    Widget? leading = heroLeading;
    if (leading == null && opsPageWasPushed(context)) {
      leading = IconButton(
        tooltip: 'Back',
        icon: Icon(Icons.arrow_back_rounded, color: onHero),
        onPressed: () => Navigator.of(context).maybePop(),
      );
    }
    final accent = atmosphere != null
        ? ModuleAtmosphere.of(atmosphere!, scheme: cs).accent
        : (heroColor ?? cs.primary);
    final rawFab = floatingActionButton ??
        (onFabPressed == null
            ? null
            : OpsCircularFab(
                onPressed: onFabPressed!,
                tooltip: fabTooltip,
                heroTag: fabHeroTag,
              ));
    final fab = rawFab == null || opsPageWasPushed(context)
        ? rawFab
        : Padding(
            padding: EdgeInsets.only(bottom: shellFabLift(context)),
            child: rawFab,
          );

    Widget sheetChild = bodyPadding == null
        ? body
        : Padding(padding: bodyPadding!, child: body);

    if (animateBody) {
      sheetChild = TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: AppMotion.slow,
        curve: AppMotion.standard,
        builder: (context, t, child) => Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, 12 * (1 - t)),
            child: child,
          ),
        ),
        child: sheetChild,
      );
    }

    return ModuleScope(
      kind: kind,
      child: Scaffold(
      backgroundColor: wash.first,
      resizeToAvoidBottomInset: resizeToAvoidBottomInset,
      floatingActionButton: fab,
      bottomNavigationBar: bottomNavigationBar,
      body: MatteBackdrop(
        colors: wash,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            OpsHeroHeader(
              title: title,
              subtitle: subtitle,
              titleBeside: titleBeside,
              titleUnder: titleUnder,
              blockColor: accent,
              trailing: heroTrailing,
              leading: leading,
              bottom: heroBottom,
              allCaps: allCaps,
              minHeight: heroMinHeight,
            ),
            Expanded(
              child: blurScrollEdge
                  ? ScrollEdgeBlur(child: sheetChild)
                  : sheetChild,
            ),
          ],
        ),
      ),
    ),
    );
  }

  /// Icon button for the dark glass masthead.
  static Widget heroIconButton({
    required BuildContext context,
    required IconData icon,
    required VoidCallback onPressed,
    String? tooltip,
    Color? heroColor,
    ModuleKind? atmosphere,
  }) {
    final fg = Theme.of(context).brightness == Brightness.dark
        ? Colors.white
        : AppColors.textPrimary;
    final _ = (heroColor, atmosphere);
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Icon(icon, color: fg),
    );
  }
}
