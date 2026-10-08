import 'package:flutter/material.dart';

import '../../../core/theme/design_tokens.dart';
import '../../../core/theme/module_atmosphere.dart';
import '../crm_card.dart';

/// One card for a create screen: a big title line, capsules, then a quiet note.
class OpsComposer extends StatelessWidget {
  const OpsComposer({
    super.key,
    required this.children,
    this.margin,
  });

  final List<Widget> children;
  final EdgeInsetsGeometry? margin;

  @override
  Widget build(BuildContext context) {
    return CRMCard(
      margin: margin ?? const EdgeInsets.only(bottom: AppSpacing.md),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const SizedBox(height: AppSpacing.md),
            children[i],
          ],
        ],
      ),
    );
  }
}

/// Borderless title. The page reads as a sentence, not a stack of boxes.
class OpsComposerTitle extends StatelessWidget {
  const OpsComposerTitle({
    super.key,
    required this.controller,
    required this.hint,
    this.validator,
    this.textCapitalization = TextCapitalization.sentences,
  });

  final TextEditingController controller;
  final String hint;
  final String? Function(String?)? validator;
  final TextCapitalization textCapitalization;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = ModuleCardFace.title(dark);
    final muted = ModuleCardFace.subtitle(dark);
    return TextFormField(
      controller: controller,
      validator: validator,
      textCapitalization: textCapitalization,
      style: TextStyle(
        color: ink,
        fontSize: 26,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.4,
        height: 1.15,
      ),
      cursorColor: ModuleCardFace.mark(
        ModuleScope.of(context),
        Theme.of(context).brightness == Brightness.dark,
      ),
      onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
      scrollPadding: EdgeInsets.only(
        bottom: MediaQuery.viewInsetsOf(context).bottom + 180,
      ),
      decoration: InputDecoration(
        isDense: true,
        hintText: hint,
        hintStyle: TextStyle(
          color: muted.withValues(alpha: 0.7),
          fontSize: 26,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.4,
        ),
        filled: false,
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        errorBorder: InputBorder.none,
        focusedErrorBorder: InputBorder.none,
        contentPadding: EdgeInsets.zero,
      ),
    );
  }
}

/// Quiet multiline line under the capsules.
class OpsComposerNote extends StatelessWidget {
  const OpsComposerNote({
    super.key,
    required this.controller,
    required this.hint,
    this.maxLines = 3,
    this.validator,
    this.keyboardType,
  });

  final TextEditingController controller;
  final String hint;
  final int maxLines;
  final String? Function(String?)? validator;
  final TextInputType? keyboardType;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = ModuleCardFace.title(dark);
    final muted = ModuleCardFace.subtitle(dark);
    return TextFormField(
      controller: controller,
      validator: validator,
      maxLines: maxLines,
      keyboardType: keyboardType,
      style: TextStyle(color: ink, fontSize: 15, height: 1.35),
      onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
      scrollPadding: EdgeInsets.only(
        bottom: MediaQuery.viewInsetsOf(context).bottom + 180,
      ),
      decoration: InputDecoration(
        isDense: true,
        hintText: hint,
        hintStyle: TextStyle(color: muted.withValues(alpha: 0.85)),
        filled: false,
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        errorBorder: InputBorder.none,
        focusedErrorBorder: InputBorder.none,
        contentPadding: const EdgeInsets.symmetric(vertical: 4),
      ),
    );
  }
}

class OpsCapsuleWrap extends StatelessWidget {
  const OpsCapsuleWrap({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: children,
    );
  }
}

/// Tappable fact: icon, label, and the current value.
class OpsCapsule extends StatelessWidget {
  const OpsCapsule({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    this.onTap,
    this.filled = false,
    this.menu = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback? onTap;
  final bool filled;
  final bool menu;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final kind = ModuleScope.of(context);
    final mark = ModuleCardFace.mark(kind, dark);
    final muted = ModuleCardFace.subtitle(dark);
    final edge = ModuleCardFace.edge(kind, dark);
    final fill = filled
        ? mark.withValues(alpha: dark ? 0.24 : 0.12)
        : ModuleCardFace.fieldFill(kind, dark);
    final valueInk = filled ? mark : muted;
    final body = Container(
          constraints: const BoxConstraints(minHeight: 36),
          padding: const EdgeInsets.fromLTRB(10, 7, 10, 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            border: Border.all(
              color: filled ? mark.withValues(alpha: dark ? 0.7 : 0.45) : edge,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: valueInk),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: muted,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(width: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 148),
                child: Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: valueInk,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (menu) ...[
                const SizedBox(width: 2),
                Icon(Icons.expand_more_rounded, size: 16, color: valueInk),
              ],
            ],
          ),
        );
    return Material(
      color: fill,
      borderRadius: BorderRadius.circular(AppRadius.pill),
      child: onTap == null
          ? body
          : InkWell(
              onTap: () {
                FocusManager.instance.primaryFocus?.unfocus();
                onTap!();
              },
              borderRadius: BorderRadius.circular(AppRadius.pill),
              child: body,
            ),
    );
  }
}

class OpsMenuOption<T> {
  const OpsMenuOption({
    required this.value,
    required this.label,
    this.menuLabel,
  });

  final T value;
  final String label;
  final String? menuLabel;
}

/// One capsule that opens a short menu. Use this for a fixed set of choices.
class OpsMenuCapsule<T> extends StatelessWidget {
  const OpsMenuCapsule({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
    this.filled = true,
  });

  final IconData icon;
  final String label;
  final T? value;
  final List<OpsMenuOption<T>> options;
  final ValueChanged<T> onChanged;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final current = options.where((o) => o.value == value).firstOrNull;
    return PopupMenuButton<T>(
      padding: EdgeInsets.zero,
      onOpened: () => FocusManager.instance.primaryFocus?.unfocus(),
      style: const ButtonStyle(
        padding: WidgetStatePropertyAll(EdgeInsets.zero),
        minimumSize: WidgetStatePropertyAll(Size.zero),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.compact,
      ),
      onSelected: onChanged,
      itemBuilder: (context) => [
        for (final option in options)
          PopupMenuItem<T>(
            value: option.value,
            child: Text(option.menuLabel ?? option.label),
          ),
      ],
      child: OpsCapsule(
        icon: icon,
        label: label,
        value: current?.label ?? 'Choose',
        filled: filled && current != null,
        menu: true,
      ),
    );
  }
}

/// Short editable value that sits in the capsule row.
class OpsInlineCapsule extends StatelessWidget {
  const OpsInlineCapsule({
    super.key,
    required this.icon,
    required this.label,
    required this.controller,
    this.hint,
    this.keyboardType,
    this.validator,
    this.prefixText,
    this.readOnly = false,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final TextEditingController controller;
  final String? hint;
  final TextInputType? keyboardType;
  final String? Function(String?)? validator;
  final String? prefixText;
  final bool readOnly;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final kind = ModuleScope.of(context);
    final mark = ModuleCardFace.mark(kind, dark);
    final muted = ModuleCardFace.subtitle(dark);
    final edge = ModuleCardFace.edge(kind, dark);
    final fill = ModuleCardFace.fieldFill(kind, dark);
    return SizedBox(
      width: 188,
      child: Container(
      constraints: const BoxConstraints(minHeight: 36),
      padding: const EdgeInsets.fromLTRB(10, 0, 10, 0),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: edge),
      ),
      child: Row(
        children: [
          Icon(icon, size: 15, color: muted),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: muted,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: TextFormField(
              controller: controller,
              keyboardType: readOnly ? TextInputType.none : keyboardType,
              validator: validator,
              readOnly: readOnly,
              showCursor: !readOnly,
              maxLines: 1,
              onTap: onTap == null
                  ? null
                  : () {
                      if (readOnly) {
                        FocusManager.instance.primaryFocus?.unfocus();
                      }
                      onTap!();
                    },
              onTapOutside: (_) =>
                  FocusManager.instance.primaryFocus?.unfocus(),
              style: TextStyle(
                color: mark,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
              scrollPadding: EdgeInsets.only(
                bottom: MediaQuery.viewInsetsOf(context).bottom + 180,
              ),
              decoration: InputDecoration(
                isDense: true,
                hintText: hint,
                prefixText: prefixText,
                prefixStyle: TextStyle(
                  color: mark,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
                hintStyle: TextStyle(
                  color: muted,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                errorBorder: InputBorder.none,
                focusedErrorBorder: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 8),
              ),
            ),
          ),
        ],
      ),
      ),
    );
  }
}
