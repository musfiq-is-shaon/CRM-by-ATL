import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme_colors.dart';
import '../../core/theme/design_tokens.dart';
import 'matte_glass.dart';

/// Carries an open header search into [OpsHeroHeader].
class HeaderSearchRequest {
  const HeaderSearchRequest({
    required this.controller,
    required this.focusNode,
    required this.hintText,
    required this.onClear,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final String hintText;
  final VoidCallback onClear;
}

/// Placed around the heading row so a search button can open the field there.
class HeaderSearchHost extends InheritedWidget {
  const HeaderSearchHost({
    super.key,
    required this.present,
    required super.child,
  });

  final ValueChanged<HeaderSearchRequest?> present;

  static HeaderSearchHost? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<HeaderSearchHost>();
  }

  @override
  bool updateShouldNotify(HeaderSearchHost oldWidget) => false;
}

/// Search and filter buttons for a page heading.
///
/// On a module heading, the field opens under the title. Elsewhere it opens
/// under the buttons.
class AppSearchFilterBar extends StatefulWidget {
  const AppSearchFilterBar({
    super.key,
    required this.controller,
    required this.hintText,
    required this.onChanged,
    required this.onClear,
    this.focusNode,
    this.onFilterTap,
    this.activeFilterCount = 0,
    this.searchUnderFilter = false,
    this.padding = AppThemeColors.searchFilterBarPadding,
  });

  final TextEditingController controller;
  final FocusNode? focusNode;
  final String hintText;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;
  final VoidCallback? onFilterTap;
  final int activeFilterCount;

  /// Filter on top, search beneath, so the heading row keeps the extra width.
  final bool searchUnderFilter;
  final EdgeInsetsGeometry padding;

  @override
  State<AppSearchFilterBar> createState() => _AppSearchFilterBarState();
}

class _AppSearchFilterBarState extends State<AppSearchFilterBar> {
  bool _open = false;
  FocusNode? _ownedFocus;

  FocusNode get _focus => widget.focusNode ?? _ownedFocus!;

  @override
  void initState() {
    super.initState();
    if (widget.focusNode == null) _ownedFocus = FocusNode();
    widget.controller.addListener(_onControllerChanged);
  }

  @override
  void didUpdateWidget(covariant AppSearchFilterBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onControllerChanged);
      widget.controller.addListener(_onControllerChanged);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    _ownedFocus?.dispose();
    super.dispose();
  }

  void _onControllerChanged() {
    widget.onChanged(widget.controller.text);
    setState(() {});
  }

  void _toggle() {
    final next = !_open;
    setState(() => _open = next);
    final host = HeaderSearchHost.maybeOf(context);
    if (next) {
      host?.present(
        HeaderSearchRequest(
          controller: widget.controller,
          focusNode: _focus,
          hintText: widget.hintText,
          onClear: widget.onClear,
        ),
      );
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _focus.requestFocus();
      });
    } else {
      host?.present(null);
      _focus.unfocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    final inHeader = HeaderSearchHost.maybeOf(context) != null;
    final tools = _ToolRow(
      open: _open,
      hasQuery: widget.controller.text.trim().isNotEmpty,
      activeFilterCount: widget.activeFilterCount,
      searchUnderFilter: widget.searchUnderFilter,
      onSearch: _toggle,
      onFilter: widget.onFilterTap,
    );
    if (inHeader) return tools;

    return Padding(
      padding: widget.padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(alignment: Alignment.centerRight, child: tools),
          AnimatedSize(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: _open
                ? Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: PopSearchField(
                      controller: widget.controller,
                      focusNode: _focus,
                      hintText: widget.hintText,
                      onClear: widget.onClear,
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }
}

class _ToolRow extends StatelessWidget {
  const _ToolRow({
    required this.open,
    required this.hasQuery,
    required this.activeFilterCount,
    required this.searchUnderFilter,
    required this.onSearch,
    required this.onFilter,
  });

  final bool open;
  final bool hasQuery;
  final int activeFilterCount;
  final bool searchUnderFilter;
  final VoidCallback onSearch;
  final VoidCallback? onFilter;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final fg = dark ? Colors.white : AppColors.textPrimary;
    final compact = searchUnderFilter && onFilter != null;
    final search = _HeadingIconButton(
      tooltip: open ? 'Close search' : 'Search',
      icon: Icons.search_rounded,
      color: fg,
      marked: open || hasQuery,
      compact: compact,
      onPressed: onSearch,
    );
    final filter = onFilter == null
        ? null
        : _HeadingIconButton(
            tooltip: activeFilterCount > 0
                ? 'Filters, $activeFilterCount active'
                : 'Filters',
            icon: Icons.tune_rounded,
            color: fg,
            count: activeFilterCount,
            compact: compact,
            onPressed: onFilter!,
          );
    if (searchUnderFilter && filter != null) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          filter,
          search,
        ],
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        search,
        if (filter != null) ...[
          const SizedBox(width: 2),
          filter,
        ],
      ],
    );
  }
}

class _HeadingIconButton extends StatelessWidget {
  const _HeadingIconButton({
    required this.tooltip,
    required this.icon,
    required this.color,
    required this.onPressed,
    this.marked = false,
    this.compact = false,
    this.count = 0,
  });

  final String tooltip;
  final IconData icon;
  final Color color;
  final VoidCallback onPressed;
  final bool marked;
  final bool compact;
  final int count;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      visualDensity: compact ? VisualDensity.standard : VisualDensity.compact,
      padding: compact ? EdgeInsets.zero : null,
      constraints: compact
          ? const BoxConstraints.tightFor(width: 32, height: 28)
          : null,
      onPressed: onPressed,
      icon: Stack(
        clipBehavior: Clip.none,
        children: [
          Icon(icon, color: color, size: compact ? 18 : 22),
          if (count > 0)
            Positioned(
              right: -6,
              top: -4,
              child: Container(
                width: 14,
                height: 14,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  count > 9 ? '9+' : '$count',
                  style: TextStyle(
                    color: Theme.of(context).brightness == Brightness.dark
                        ? AppColors.charcoal
                        : Colors.white,
                    fontSize: 8,
                    fontWeight: FontWeight.w700,
                    height: 1,
                  ),
                ),
              ),
            ),
        ],
      ),
      style: IconButton.styleFrom(
        backgroundColor:
            marked ? color.withValues(alpha: 0.12) : Colors.transparent,
        foregroundColor: color,
        tapTargetSize: compact ? MaterialTapTargetSize.shrinkWrap : null,
        minimumSize: compact ? const Size(32, 28) : null,
        fixedSize: compact ? const Size(32, 28) : null,
        padding: compact ? EdgeInsets.zero : null,
      ),
    );
  }
}

class PopSearchField extends StatefulWidget {
  const PopSearchField({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.hintText,
    required this.onClear,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final String hintText;
  final VoidCallback onClear;

  @override
  State<PopSearchField> createState() => _PopSearchFieldState();
}

class _PopSearchFieldState extends State<PopSearchField> {
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_rebuild);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.focusNode.requestFocus();
    });
  }

  @override
  void didUpdateWidget(covariant PopSearchField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_rebuild);
      widget.controller.addListener(_rebuild);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_rebuild);
    super.dispose();
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final textPrimary = AppThemeColors.textPrimaryColor(context);
    final textSecondary = AppThemeColors.textSecondaryColor(context);
    final textTertiary = AppThemeColors.textTertiaryColor(context);
    final primary = Theme.of(context).colorScheme.primary;
    final hasText = widget.controller.text.isNotEmpty;

    return GlassSurface(
      borderRadius: BorderRadius.circular(AppRadius.pill),
      sigma: 8,
      child: SizedBox(
        height: 42,
        child: TextField(
          controller: widget.controller,
          focusNode: widget.focusNode,
          style: AppTypography.input(context)?.copyWith(color: textPrimary),
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: widget.hintText,
            hintStyle: AppTypography.bodySmall(context)?.copyWith(
              color: textTertiary,
            ),
            prefixIcon: Icon(Icons.search, color: textSecondary, size: 20),
            suffixIcon: hasText
                ? IconButton(
                    tooltip: 'Clear search',
                    icon: Icon(Icons.close_rounded, color: textSecondary, size: 18),
                    onPressed: widget.onClear,
                  )
                : null,
            filled: true,
            fillColor: Colors.transparent,
            contentPadding: const EdgeInsets.symmetric(vertical: 10),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.pill),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.pill),
              borderSide: BorderSide.none,
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.pill),
              borderSide: BorderSide(color: primary, width: 1.5),
            ),
          ),
        ),
      ),
    );
  }
}
