import 'package:flutter/material.dart';

import '../../core/theme/design_tokens.dart';
import '../../core/theme/module_atmosphere.dart';
import '../../core/theme/theme_extensions.dart';
import 'crm_card.dart';

class CRMTextField extends StatelessWidget {
  final String label;
  final String? hint;
  final TextEditingController? controller;
  final String? Function(String?)? validator;
  final TextInputType? keyboardType;
  final bool obscureText;
  final Widget? prefixIcon;
  final Widget? suffixIcon;
  final int maxLines;
  final bool enabled;
  final void Function(String)? onChanged;
  final void Function(String)? onSubmitted;
  final FocusNode? focusNode;
  final TextInputAction? textInputAction;
  final bool autofocus;
  /// When true, does not register autofill hints (avoids OS password-manager auto-fill).
  final bool disableAutofill;
  final VoidCallback? onTap;

  const CRMTextField({
    super.key,
    required this.label,
    this.hint,
    this.controller,
    this.validator,
    this.keyboardType,
    this.obscureText = false,
    this.prefixIcon,
    this.suffixIcon,
    this.maxLines = 1,
    this.enabled = true,
    this.onChanged,
    this.onSubmitted,
    this.focusNode,
    this.textInputAction,
    this.autofocus = false,
    this.disableAutofill = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final kind = ModuleScope.of(context);
    final onCard = kind != ModuleKind.utility;
    final fill = onCard
        ? ModuleCardFace.fieldFill(kind, dark)
        : (dark
            ? Colors.white.withValues(alpha: 0.18)
            : Colors.white.withValues(alpha: 0.8));
    final ink = onCard ? ModuleCardFace.title(dark) : null;
    final muted = onCard ? ModuleCardFace.subtitle(dark) : null;
    final edge = onCard ? ModuleCardFace.edge(kind, dark) : null;
    final mark = onCard ? ModuleCardFace.mark(kind, dark) : cs.primary;
    final singleLine = maxLines == 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTypography.label(context)?.copyWith(color: muted),
        ),
        const SizedBox(height: AppSpacing.sm),
        TextFormField(
          controller: controller,
          validator: validator,
          keyboardType: keyboardType,
          obscureText: obscureText,
          maxLines: maxLines,
          enabled: enabled,
          onChanged: onChanged,
          onFieldSubmitted: onSubmitted,
          focusNode: focusNode,
          textInputAction: textInputAction,
          autofocus: autofocus,
          onTap: onTap,
          autofillHints: disableAutofill ? const [] : null,
          enableSuggestions: !disableAutofill,
          autocorrect: !disableAutofill,
          style: AppTypography.input(context)?.copyWith(color: ink),
          cursorColor: mark,
          onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
          scrollPadding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom + 180,
          ),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: muted == null
                ? null
                : TextStyle(color: muted.withValues(alpha: 0.8)),
            prefixIcon: prefixIcon,
            suffixIcon: suffixIcon,
            filled: true,
            fillColor: fill,
            constraints: singleLine
                ? const BoxConstraints(minHeight: AppSizes.textFieldHeight)
                : null,
            contentPadding: EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: singleLine ? AppSpacing.md : AppSpacing.lg,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.md),
              borderSide: BorderSide(
                color: edge ?? cs.outlineVariant.withValues(alpha: 0.65),
              ),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.md),
              borderSide: BorderSide(
                color: edge ?? cs.outlineVariant.withValues(alpha: 0.55),
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.md),
              borderSide: BorderSide(color: mark, width: 1.5),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.md),
              borderSide: BorderSide(color: cs.error),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.md),
              borderSide: BorderSide(color: cs.error, width: 2),
            ),
            errorStyle: AppTypography.error(context),
          ),
        ),
      ],
    );
  }
}
