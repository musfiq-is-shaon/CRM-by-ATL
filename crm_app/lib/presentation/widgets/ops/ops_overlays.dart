import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/services/app_haptics.dart';
import '../../../core/theme/design_tokens.dart';
import '../../../core/theme/live_blur.dart';
import '../matte_glass.dart';
import '../crm_button.dart';
import 'ops_form_scaffold.dart';

const _popupBarrier = Color(0x47000000);

/// Solid frost for centered modals and sheets. The page shows through the blur behind them.
Color opsModalFill(bool dark) => dark
    ? const Color(0xF2161412)
    : Colors.white.withValues(alpha: 0.96);

Widget _blurredBarrier(Widget barrier) {
  return modalBlur(sigma: 20, child: barrier);
}

class _BlurDialogRoute<T> extends DialogRoute<T> {
  _BlurDialogRoute({
    required super.context,
    required super.builder,
    super.themes,
    super.barrierColor,
    super.barrierDismissible,
    super.barrierLabel,
    super.useSafeArea,
    super.settings,
    super.anchorPoint,
  });

  @override
  Widget buildModalBarrier() => _blurredBarrier(super.buildModalBarrier());
}

class _BlurGeneralRoute<T> extends RawDialogRoute<T> {
  _BlurGeneralRoute({
    required super.pageBuilder,
    super.barrierDismissible,
    super.barrierLabel,
    super.barrierColor,
    super.transitionDuration,
    super.transitionBuilder,
  });

  @override
  Widget buildModalBarrier() => _blurredBarrier(super.buildModalBarrier());
}

class _BlurSheetRoute<T> extends ModalBottomSheetRoute<T> {
  _BlurSheetRoute({
    required super.builder,
    super.capturedThemes,
    required super.isScrollControlled,
    super.barrierLabel,
    super.barrierOnTapHint,
    super.backgroundColor,
    super.elevation,
    super.shape,
    super.clipBehavior,
    super.constraints,
    super.isDismissible,
    super.modalBarrierColor,
    super.enableDrag,
    super.showDragHandle,
    super.settings,
    super.useSafeArea,
  });

  @override
  Widget buildModalBarrier() => _blurredBarrier(super.buildModalBarrier());
}

Future<T?> _showBlurredGeneral<T>({
  required BuildContext context,
  required RoutePageBuilder pageBuilder,
  required bool barrierDismissible,
  required String barrierLabel,
  required Color barrierColor,
  required Duration transitionDuration,
  required RouteTransitionsBuilder transitionBuilder,
}) {
  return Navigator.of(context, rootNavigator: true).push<T>(
    _BlurGeneralRoute<T>(
      pageBuilder: pageBuilder,
      barrierDismissible: barrierDismissible,
      barrierLabel: barrierLabel,
      barrierColor: barrierColor,
      transitionDuration: transitionDuration,
      transitionBuilder: transitionBuilder,
    ),
  );
}

/// Dialog with the page behind it frosted.
Future<T?> showBlurDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
  Color? barrierColor,
  String? barrierLabel,
  bool useRootNavigator = true,
  bool useSafeArea = true,
  RouteSettings? routeSettings,
  Offset? anchorPoint,
}) {
  final navigator = Navigator.of(context, rootNavigator: useRootNavigator);
  return navigator.push<T>(
    _BlurDialogRoute<T>(
      context: context,
      builder: (dialogContext) {
        final dark = Theme.of(dialogContext).brightness == Brightness.dark;
        return Theme(
          data: Theme.of(dialogContext).copyWith(
            dialogTheme: Theme.of(dialogContext).dialogTheme.copyWith(
              backgroundColor: opsModalFill(dark),
              surfaceTintColor: Colors.transparent,
              elevation: 0,
            ),
          ),
          child: builder(dialogContext),
        );
      },
      themes: InheritedTheme.capture(from: context, to: navigator.context),
      barrierColor: barrierColor ?? _popupBarrier,
      barrierDismissible: barrierDismissible,
      barrierLabel: barrierLabel,
      useSafeArea: useSafeArea,
      settings: routeSettings,
      anchorPoint: anchorPoint,
    ),
  );
}

/// Bottom sheet with the page behind it frosted.
Future<T?> showBlurModalBottomSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  Color? backgroundColor,
  double? elevation,
  ShapeBorder? shape,
  Clip? clipBehavior,
  BoxConstraints? constraints,
  Color? barrierColor,
  bool isScrollControlled = false,
  bool useRootNavigator = false,
  bool isDismissible = true,
  bool enableDrag = true,
  bool? showDragHandle,
  bool useSafeArea = false,
  RouteSettings? routeSettings,
}) {
  final navigator = Navigator.of(context, rootNavigator: useRootNavigator);
  final localizations = MaterialLocalizations.of(context);
  return navigator.push<T>(
    _BlurSheetRoute<T>(
      builder: builder,
      capturedThemes: InheritedTheme.capture(
        from: context,
        to: navigator.context,
      ),
      isScrollControlled: isScrollControlled,
      barrierLabel: localizations.scrimLabel,
      barrierOnTapHint: localizations.scrimOnTapHint(
        localizations.bottomSheetLabel,
      ),
      backgroundColor: backgroundColor,
      elevation: elevation,
      shape: shape,
      clipBehavior: clipBehavior,
      constraints: constraints,
      isDismissible: isDismissible,
      modalBarrierColor: barrierColor ?? _popupBarrier,
      enableDrag: enableDrag,
      showDragHandle: showDragHandle,
      settings: routeSettings,
      useSafeArea: useSafeArea,
    ),
  );
}

/// Date picker with the page behind it frosted.
Future<DateTime?> showBlurDatePicker({
  required BuildContext context,
  DateTime? initialDate,
  required DateTime firstDate,
  required DateTime lastDate,
  DateTime? currentDate,
  String? helpText,
  SelectableDayPredicate? selectableDayPredicate,
  TransitionBuilder? builder,
}) {
  const calendar = GregorianCalendarDelegate();
  final start = calendar.dateOnly(firstDate);
  final end = calendar.dateOnly(lastDate);
  final initial = initialDate == null ? null : calendar.dateOnly(initialDate);
  final dialog = DatePickerDialog(
    initialDate: initial,
    firstDate: start,
    lastDate: end,
    currentDate: currentDate,
    helpText: helpText,
    selectableDayPredicate: selectableDayPredicate,
  );
  return showBlurDialog<DateTime>(
    context: context,
    builder: (ctx) => builder == null ? dialog : builder(ctx, dialog),
  );
}

/// Time picker with the page behind it frosted.
Future<TimeOfDay?> showBlurTimePicker({
  required BuildContext context,
  required TimeOfDay initialTime,
  TransitionBuilder? builder,
}) {
  final dialog = TimePickerDialog(initialTime: initialTime);
  return showBlurDialog<TimeOfDay>(
    context: context,
    builder: (ctx) => builder == null ? dialog : builder(ctx, dialog),
  );
}

/// Date range picker with the page behind it frosted.
Future<DateTimeRange?> showBlurDateRangePicker({
  required BuildContext context,
  DateTimeRange? initialDateRange,
  required DateTime firstDate,
  required DateTime lastDate,
  TransitionBuilder? builder,
}) {
  const calendar = GregorianCalendarDelegate();
  final start = calendar.dateOnly(firstDate);
  final end = calendar.dateOnly(lastDate);
  final range = initialDateRange == null
      ? null
      : calendar.datesOnly(initialDateRange);
  final dialog = DateRangePickerDialog(
    initialDateRange: range,
    firstDate: start,
    lastDate: end,
  );
  return showBlurDialog<DateTimeRange>(
    context: context,
    builder: (ctx) => builder == null ? dialog : builder(ctx, dialog),
  );
}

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

  return _showBlurredGeneral<bool>(
    context: context,
    barrierDismissible: barrierDismissible,
    barrierLabel: 'Dismiss',
    barrierColor: _popupBarrier,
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

  return showBlurModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    showDragHandle: showDragHandle,
    backgroundColor: opsModalFill(dark),
    elevation: 0,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(AppRadius.xxl),
      ),
    ),
    builder: (ctx) => Theme(
      data: Theme.of(ctx).copyWith(
        bottomSheetTheme: Theme.of(ctx).bottomSheetTheme.copyWith(
          backgroundColor: opsModalFill(dark),
          surfaceTintColor: Colors.transparent,
          elevation: 0,
        ),
      ),
      child: modalBlur(sigma: 22, child: builder(ctx)),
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

  return _showBlurredGeneral<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close',
    barrierColor: _popupBarrier,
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

  return _showBlurredGeneral<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close',
    barrierColor: _popupBarrier,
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
                child: modalBlur(
                  sigma: 22,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: opsModalFill(dark),
                    ),
                    child: ListView(
                      shrinkWrap: true,
                      primary: false,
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
                  child: modalBlur(
                    sigma: 22,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: opsModalFill(widget.dark),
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
