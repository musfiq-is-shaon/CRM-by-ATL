import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/design_tokens.dart';
import '../../../core/theme/module_atmosphere.dart';
import '../crm_button.dart';
import '../crm_card.dart';
import 'ops_module_scaffold.dart';

/// Marks a form that is presented in [showOpsFormSheet].
class OpsFormSheetScope extends InheritedWidget {
  const OpsFormSheetScope({super.key, required super.child});

  static bool isSheet(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<OpsFormSheetScope>() !=
        null;
  }

  @override
  bool updateShouldNotify(covariant OpsFormSheetScope oldWidget) => false;
}

/// Form chrome: gradient hero + overlapping sheet + sticky primary CTA.
class OpsFormScaffold extends StatelessWidget {
  const OpsFormScaffold({
    super.key,
    required this.title,
    required this.body,
    required this.onSubmit,
    this.subtitle,
    this.atmosphere,
    this.heroColor,
    this.submitLabel = 'Save',
    this.submitLoading = false,
    this.submitLoadingText = 'Saving…',
    this.submitEnabled = true,
    this.heroTrailing,
    this.heroLeading,
    this.showBack = true,
    this.bottomExtra,
    this.overlap = 28,
  });

  final String title;
  final String? subtitle;
  final ModuleKind? atmosphere;
  final Color? heroColor;
  final Widget body;
  final VoidCallback? onSubmit;
  final String submitLabel;
  final bool submitLoading;
  final String submitLoadingText;
  final bool submitEnabled;
  final Widget? heroTrailing;
  final Widget? heroLeading;
  final bool showBack;
  final Widget? bottomExtra;
  final double overlap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final atm = atmosphere != null
        ? ModuleAtmosphere.of(atmosphere!, scheme: cs)
        : null;
    final accent = atm?.accent ?? heroColor ?? cs.primary;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final onHero = dark ? Colors.white : AppColors.textPrimary;
    final kind = atmosphere ?? ModuleKind.utility;
    final bar = ModuleCardFace.face(kind, dark);
    final fieldFill = ModuleCardFace.fieldFill(kind, dark);
    final fieldInk = ModuleCardFace.title(dark);
    final fieldMuted = ModuleCardFace.subtitle(dark);
    final fieldEdge = ModuleCardFace.edge(kind, dark);
    final fieldMark = ModuleCardFace.mark(kind, dark);

    final sheet = OpsFormSheetScope.isSheet(context);
    final theme = Theme.of(context).copyWith(
      colorScheme: Theme.of(context).colorScheme.copyWith(
        primary: fieldMark,
        onPrimary: AppColors.onAccent(fieldMark),
      ),
      inputDecorationTheme: Theme.of(context).inputDecorationTheme.copyWith(
        filled: true,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 10,
        ),
        fillColor: fieldFill,
        labelStyle: TextStyle(color: fieldMuted, fontWeight: FontWeight.w600),
        hintStyle: TextStyle(color: fieldMuted.withValues(alpha: 0.8)),
        floatingLabelStyle: TextStyle(
          color: fieldMark,
          fontWeight: FontWeight.w600,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: fieldEdge),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: fieldMark, width: 1.5),
        ),
      ),
      textTheme: Theme.of(context).textTheme.apply(
        bodyColor: fieldInk,
        displayColor: fieldInk,
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: fieldInk,
          side: BorderSide(color: fieldMark),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
    );
    final buttonBar = DecoratedBox(
      decoration: BoxDecoration(
        color: bar,
        border: Border(top: BorderSide(color: fieldEdge)),
      ),
      child: SafeArea(
        top: false,
        bottom: !sheet && MediaQuery.viewInsetsOf(context).bottom == 0,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.md,
            AppSpacing.lg,
            AppSpacing.md,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (bottomExtra != null) ...[
                bottomExtra!,
                const SizedBox(height: AppSpacing.sm),
              ],
              CRMButton(
                text: submitLabel,
                loadingText: submitLoadingText,
                isFullWidth: true,
                isLoading: submitLoading,
                onPressed: submitEnabled && !submitLoading ? onSubmit : null,
              ),
            ],
          ),
        ),
      ),
    );

    if (sheet) {
      final caption = (subtitle ?? '').isEmpty
          ? null
          : Text(
              subtitle!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: fieldMuted, fontSize: 12),
            );
      return ModuleScope(
        kind: kind,
        child: Material(
          color: bar,
          child: Theme(
            data: theme,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 8, 12, 4),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: 'Close',
                        onPressed: () {
                          FocusManager.instance.primaryFocus?.unfocus();
                          Navigator.of(context).maybePop();
                        },
                        icon: Icon(Icons.close_rounded, color: fieldInk),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color: fieldMark,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: fieldInk,
                                      fontSize: 18,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            ?caption,
                          ],
                        ),
                      ),
                      ?heroTrailing,
                    ],
                  ),
                ),
                Flexible(
                  fit: FlexFit.loose,
                  child: body,
                ),
                buttonBar,
              ],
            ),
          ),
        ),
      );
    }

    final themed = Theme(
      data: theme,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: body),
          buttonBar,
        ],
      ),
    );

    Widget? leading = heroLeading;
    if (leading == null && showBack && Navigator.of(context).canPop()) {
      leading = IconButton(
        tooltip: 'Back',
        icon: Icon(Icons.arrow_back_rounded, color: onHero),
        onPressed: () => Navigator.of(context).maybePop(),
      );
    }

    return _KeepFocusedFieldVisible(
      child: OpsModuleScaffold(
      title: title,
      subtitle: subtitle,
      atmosphere: atmosphere,
      heroColor: atmosphere == null ? accent : null,
      heroLeading: leading,
      heroTrailing: heroTrailing,
      overlap: overlap,
      heroMinHeight: atm?.heroMinHeight ?? 140,
      allCaps: atm?.allCaps,
      body: themed,
    ),
    );
  }
}

/// After the keyboard opens, scroll the focused field into view.
class _KeepFocusedFieldVisible extends StatefulWidget {
  const _KeepFocusedFieldVisible({required this.child});

  final Widget child;

  @override
  State<_KeepFocusedFieldVisible> createState() =>
      _KeepFocusedFieldVisibleState();
}

class _KeepFocusedFieldVisibleState extends State<_KeepFocusedFieldVisible> {
  double _inset = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final inset = MediaQuery.viewInsetsOf(context).bottom;
    if (inset == _inset) return;
    final opened = inset > _inset;
    _inset = inset;
    if (!opened) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final focusContext = FocusManager.instance.primaryFocus?.context;
      if (focusContext == null || !focusContext.mounted) return;
      Scrollable.ensureVisible(
        focusContext,
        alignment: 0.3,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
