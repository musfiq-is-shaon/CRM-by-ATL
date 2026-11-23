import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/design_tokens.dart';
import '../../../core/theme/module_atmosphere.dart';
import '../app_search_filter_bar.dart';

/// Compact glass masthead. Module color is not painted behind the title.
class OpsHeroHeader extends StatelessWidget {
  const OpsHeroHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.titleBeside,
    this.titleUnder,
    this.blockColor,
    this.atmosphere,
    this.leading,
    this.trailing,
    this.bottom,
    this.allCaps,
    this.minHeight,
    this.padding,
  });

  final String title;
  final String? subtitle;

  /// Sits on the same line as [title], after the words.
  final Widget? titleBeside;

  /// Sits on the next line, directly under [title].
  final Widget? titleUnder;

  /// Kept for existing call sites. The masthead no longer fills with this color.
  final Color? blockColor;
  final ModuleAtmosphere? atmosphere;
  final Widget? leading;
  final Widget? trailing;
  final Widget? bottom;
  final bool? allCaps;
  final double? minHeight;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final _ = (blockColor, atmosphere, allCaps, minHeight);
    return _HeroFrame(
      title: title,
      subtitle: subtitle,
      titleBeside: titleBeside,
      titleUnder: titleUnder,
      leading: leading,
      trailing: trailing,
      bottom: bottom,
      padding: padding,
    );
  }
}

class _HeroFrame extends StatefulWidget {
  const _HeroFrame({
    required this.title,
    required this.subtitle,
    required this.titleBeside,
    required this.titleUnder,
    required this.leading,
    required this.trailing,
    required this.bottom,
    required this.padding,
  });

  final String title;
  final String? subtitle;
  final Widget? titleBeside;
  final Widget? titleUnder;
  final Widget? leading;
  final Widget? trailing;
  final Widget? bottom;
  final EdgeInsetsGeometry? padding;

  @override
  State<_HeroFrame> createState() => _HeroFrameState();
}

class _HeroFrameState extends State<_HeroFrame> {
  HeaderSearchRequest? _search;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final fg = dark ? Colors.white : AppColors.textPrimary;
    final muted = fg.withValues(alpha: dark ? 0.78 : 0.72);

    return SafeArea(
      bottom: false,
      child: Padding(
        padding: widget.padding ??
            const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.sm,
            ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            HeaderSearchHost(
              present: (request) {
                if (!mounted) return;
                setState(() => _search = request);
              },
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (widget.leading != null) ...[
                    widget.leading!,
                    const SizedBox(width: AppSpacing.xs),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Flexible(
                              child: Text(
                                widget.title,
                                softWrap: true,
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.screenTitle(context)
                                    ?.copyWith(
                                  color: fg,
                                  fontSize: 28,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: -0.4,
                                  height: widget.titleUnder != null ? 1 : null,
                                ),
                              ),
                            ),
                            if (widget.titleBeside != null)
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.only(left: 8),
                                  child: widget.titleBeside!,
                                ),
                              ),
                          ],
                        ),
                        if (widget.titleUnder != null) widget.titleUnder!,
                        if (widget.subtitle != null &&
                            widget.subtitle!.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            widget.subtitle!,
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(
                                  color: muted,
                                  fontWeight: FontWeight.w500,
                                ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (widget.trailing != null) ...[
                    const SizedBox(width: 4),
                    widget.trailing!,
                  ],
                ],
              ),
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: _search == null
                  ? const SizedBox(width: double.infinity)
                  : Padding(
                      padding: const EdgeInsets.only(top: 8, right: 8),
                      child: PopSearchField(
                        controller: _search!.controller,
                        focusNode: _search!.focusNode,
                        hintText: _search!.hintText,
                        onClear: _search!.onClear,
                      ),
                    ),
            ),
            if (widget.bottom != null) ...[
              const SizedBox(height: 4),
              widget.bottom!,
            ],
          ],
        ),
      ),
    );
  }
}
