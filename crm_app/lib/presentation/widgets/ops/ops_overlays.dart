import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/services/app_haptics.dart';
import '../../../core/theme/design_tokens.dart';
import '../matte_glass.dart';
import '../crm_button.dart';
import 'ops_form_scaffold.dart';

Future<bool?> showOpsConfirmDialog({
  required BuildContext context,
  required String title,
  String? message,
  Widget? content,
  String confirmLabel = 'Confirm',
  String cancelLabel = 'Cancel',
  bool isDestructive = false,
  bool barrierDismissible = true,
}) {
  AppHaptics.holdComplete();
  HapticFeedback.selectionClick();

  return showGeneralDialog<bool>(
    context: context,
    barrierDismissible: barrierDismissible,
    barrierLabel: 'Dismiss',
    barrierColor: Colors.black.withValues(alpha: 0.55),
    transitionDuration: AppMotion.normal,
    pageBuilder: (ctx, anim, secondary) {
      return SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: GlassSurface(
              borderRadius: BorderRadius.circular(AppRadius.xxl),
              sigma: 10,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 400),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(title, style: AppTypography.screenTitle(ctx)),
                      if (message != null && message.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.md),
                        Text(message, style: AppTypography.body(ctx)),
                      ],
                      if (content != null) ...[
                        const SizedBox(height: AppSpacing.md),
                        content,
                      ],
                      const SizedBox(height: AppSpacing.xl),
                      Row(
                        children: [
                          Expanded(
                            child: CRMButton(
                              text: cancelLabel,
                              type: CRMButtonType.secondary,
                              onPressed: () => Navigator.of(ctx).pop(false),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: CRMButton(
                              text: confirmLabel,
                              type: isDestructive
                                  ? CRMButtonType.danger
                                  : CRMButtonType.primary,
                              onPressed: () => Navigator.of(ctx).pop(true),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
    transitionBuilder: (ctx, anim, secondary, child) {
      final curved = CurvedAnimation(
        parent: anim,
        curve: AppMotion.emphasizedDecel,
        reverseCurve: AppMotion.standard.flipped,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.94, end: 1).animate(curved),
          child: child,
        ),
      );
    },
  );
}

/// Premium confirm / alert dialog matching Ops chrome.
Future<T?> showOpsDialog<T>({
  required BuildContext context,
  required String title,
  String? message,
  Widget? content,
  String confirmLabel = 'Confirm',
  String cancelLabel = 'Cancel',
  bool isDestructive = false,
  bool barrierDismissible = true,
}) {
  return showOpsConfirmDialog(
    context: context,
    title: title,
    message: message,
    content: content,
    confirmLabel: confirmLabel,
    cancelLabel: cancelLabel,
    isDestructive: isDestructive,
    barrierDismissible: barrierDismissible,
  ).then((v) => v as T?);
}

/// Unified Ops bottom sheet (radius 32, surface, drag handle).
Future<T?> showOpsBottomSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = true,
  bool showDragHandle = true,
}) {
  AppHaptics.holdComplete();
  HapticFeedback.selectionClick();
  final dark = Theme.of(context).brightness == Brightness.dark;

  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    showDragHandle: showDragHandle,
    backgroundColor: dark
        ? const Color(0x66161412)
        : Colors.white.withValues(alpha: 0.55),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(AppRadius.xxl),
      ),
    ),
    builder: (ctx) => BackdropFilter(
      filter: ui.ImageFilter.blur(sigmaX: 22, sigmaY: 22),
      child: builder(ctx),
    ),
  );
}

/// Create form, centered. It scales in from the middle of the screen.
///
/// The card sits in the space above the keyboard, and the focused field is
/// scrolled clear of the keyboard and the save button. A left-edge swipe
/// closes the card, not the page underneath.
Future<T?> showOpsFormSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
}) {
  AppHaptics.holdComplete();
  HapticFeedback.selectionClick();
  final dark = Theme.of(context).brightness == Brightness.dark;

  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close',
    barrierColor: Colors.black.withValues(alpha: 0.45),
    transitionDuration: AppMotion.normal,
    pageBuilder: (ctx, _, _) {
      return _OpsCenterForm(dark: dark, builder: builder);
    },
    transitionBuilder: (context, animation, _, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.92, end: 1).animate(curved),
          alignment: Alignment.center,
          child: child,
        ),
      );
    },
  );
}

/// Compact detail card. It scales in from the middle and hugs its content.
///
/// A left-edge swipe closes the card, not the page underneath.
Future<T?> showOpsCenterCard<T>({
  required BuildContext context,
  required WidgetBuilder builder,
}) {
  final dark = Theme.of(context).brightness == Brightness.dark;

  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close',
    barrierColor: Colors.black.withValues(alpha: 0.45),
    transitionDuration: AppMotion.normal,
    pageBuilder: (ctx, _, _) {
      return _OpsCenterCard(dark: dark, builder: builder);
    },
    transitionBuilder: (context, animation, _, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.92, end: 1).animate(curved),
          alignment: Alignment.center,
          child: child,
        ),
      );
    },
  );
}

class _OpsCenterCard extends StatelessWidget {
  const _OpsCenterCard({required this.dark, required this.builder});

  final bool dark;
  final WidgetBuilder builder;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final keyboard = media.viewInsets.bottom;
    final available = media.size.height - keyboard - 48;
    final preferred = media.size.height * 0.72;
    final maxHeight = available <= 0
        ? 0.0
        : (available < preferred ? available : preferred);
    final cardWidth = media.size.width > 560 ? 440.0 : media.size.width - 40;

    return Stack(
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(20, 24, 20, 24 + keyboard),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: cardWidth,
                maxHeight: maxHeight,
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.xxl),
                child: BackdropFilter(
                  filter: ui.ImageFilter.blur(sigmaX: 22, sigmaY: 22),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: dark
                          ? const Color(0xF2161412)
                          : Colors.white.withValues(alpha: 0.96),
                    ),
                    child: ListView(
                      shrinkWrap: true,
                      padding: EdgeInsets.zero,
                      children: [
                        Builder(builder: builder),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        Positioned(
          left: 0,
          top: 0,
          bottom: 0,
          width: 20,
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onHorizontalDragEnd: (details) {
              final velocity = details.primaryVelocity ?? 0;
              if (velocity <= 250) return;
              FocusManager.instance.primaryFocus?.unfocus();
              Navigator.of(context).maybePop();
            },
          ),
        ),
      ],
    );
  }
}

class _OpsCenterForm extends StatefulWidget {
  const _OpsCenterForm({required this.dark, required this.builder});

  final bool dark;
  final WidgetBuilder builder;

  @override
  State<_OpsCenterForm> createState() => _OpsCenterFormState();
}

class _OpsCenterFormState extends State<_OpsCenterForm> {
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
        alignment: 0.25,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final keyboard = media.viewInsets.bottom;
    final screenHeight = media.size.height;
    final available = screenHeight - keyboard - 36;
    final preferred = screenHeight * 0.84;
    final cardHeight = available <= 0
        ? 0.0
        : (available < preferred ? available : preferred);
    final cardWidth = media.size.width > 560 ? 480.0 : media.size.width - 40;

    return Stack(
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(20, 16, 20, 16 + keyboard),
          child: MediaQuery.removeViewInsets(
            removeBottom: true,
            context: context,
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: cardWidth,
                  maxHeight: cardHeight,
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.xxl),
                  child: BackdropFilter(
                    filter: ui.ImageFilter.blur(sigmaX: 22, sigmaY: 22),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: widget.dark
                            ? const Color(0xF2161412)
                            : Colors.white.withValues(alpha: 0.96),
                      ),
                      child: OpsFormSheetScope(
                        child: Builder(builder: widget.builder),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        Positioned(
          left: 0,
          top: 0,
          bottom: 0,
          width: 20,
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onHorizontalDragEnd: (details) {
              final velocity = details.primaryVelocity ?? 0;
              if (velocity <= 250) return;
              FocusManager.instance.primaryFocus?.unfocus();
              Navigator.of(context).maybePop();
            },
          ),
        ),
      ],
    );
  }
}
