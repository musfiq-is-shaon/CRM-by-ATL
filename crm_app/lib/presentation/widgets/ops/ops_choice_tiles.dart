import 'package:flutter/material.dart';

import '../../../core/theme/design_tokens.dart';
import '../../../core/theme/module_atmosphere.dart';
import '../crm_card.dart';

class OpsChoiceItem<T> {
  const OpsChoiceItem({
    required this.value,
    required this.label,
    this.subtitle,
  });

  final T value;
  final String label;
  final String? subtitle;
}

/// Card / pill choice group — replaces RadioListTile on forms.
class OpsChoiceTiles<T> extends StatelessWidget {
  const OpsChoiceTiles({
    super.key,
    required this.items,
    required this.value,
    required this.onChanged,
    this.compact = false,
  });

  final List<OpsChoiceItem<T>> items;
  final T? value;
  final ValueChanged<T> onChanged;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final kind = ModuleScope.of(context);
    final mark = ModuleCardFace.mark(kind, dark);
    final fill = ModuleCardFace.fieldFill(kind, dark);
    final ink = ModuleCardFace.title(dark);
    final muted = ModuleCardFace.subtitle(dark);
    final edge = ModuleCardFace.edge(kind, dark);

    if (compact) {
      return Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.sm,
        children: [
          for (final item in items)
            _Pill(
              label: item.label,
              selected: item.value == value,
              onTap: () => onChanged(item.value),
              selectedBg: mark,
              idleBg: fill,
              idleFg: ink,
              edge: edge,
            ),
        ],
      );
    }

    return Column(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(height: AppSpacing.sm),
          _CardChoice(
            label: items[i].label,
            subtitle: items[i].subtitle,
            selected: items[i].value == value,
            onTap: () => onChanged(items[i].value),
            mark: mark,
            fill: fill,
            ink: ink,
            muted: muted,
            edge: edge,
          ),
        ],
      ],
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.label,
    required this.selected,
    required this.selectedBg,
    required this.idleBg,
    required this.idleFg,
    required this.edge,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color selectedBg;
  final Color idleBg;
  final Color idleFg;
  final Color edge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bg = selected ? selectedBg : idleBg;
    final fg = selected ? const Color(0xFF16141A) : idleFg;

    return Material(
      color: bg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.pill),
        side: BorderSide(color: selected ? selectedBg : edge),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        child: Container(
          height: AppSizes.chipHeight,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: fg,
            ),
          ),
        ),
      ),
    );
  }
}

class _CardChoice extends StatelessWidget {
  const _CardChoice({
    required this.label,
    required this.selected,
    required this.onTap,
    required this.mark,
    required this.fill,
    required this.ink,
    required this.muted,
    required this.edge,
    this.subtitle,
  });

  final String label;
  final String? subtitle;
  final bool selected;
  final VoidCallback onTap;
  final Color mark;
  final Color fill;
  final Color ink;
  final Color muted;
  final Color edge;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadius.lg);
    return Material(
      color: selected
          ? Color.alphaBlend(mark.withValues(alpha: 0.22), fill)
          : fill,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(
          color: selected ? mark : edge,
          width: selected ? 1.5 : 1,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.md,
          ),
          child: Row(
            children: [
              Icon(
                selected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_off_rounded,
                color: selected ? mark : muted,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: AppTypography.cardTitle(context)?.copyWith(
                        color: ink,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (subtitle != null && subtitle!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        style: AppTypography.bodySmall(context)?.copyWith(
                          color: muted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
