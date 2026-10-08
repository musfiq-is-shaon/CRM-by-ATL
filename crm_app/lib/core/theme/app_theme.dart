import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';
import 'app_page_transitions.dart';
import 'design_tokens.dart';

/// SF Pro proxies. On iPhone these resolve to the system Cupertino faces.
const cupertinoTextFamily = 'CupertinoSystemText';
const cupertinoDisplayFamily = 'CupertinoSystemDisplay';

bool get _appleSystemFont =>
    defaultTargetPlatform == TargetPlatform.iOS ||
    defaultTargetPlatform == TargetPlatform.macOS;

/// Cupertino face on iPhone. Elsewhere, Inter, which has real weight files
/// so bold text is not a smeared fake-bold.
TextStyle uiTextStyle({
  double? fontSize,
  FontWeight? fontWeight,
  Color? color,
  double? height,
  double? letterSpacing,
}) {
  final weight = fontWeight ?? FontWeight.w400;
  if (_appleSystemFont) {
    return TextStyle(
      fontFamily: (fontSize ?? 17) >= 20
          ? cupertinoDisplayFamily
          : cupertinoTextFamily,
      fontSize: fontSize,
      fontWeight: weight,
      color: color,
      height: height,
      letterSpacing: letterSpacing,
      decoration: TextDecoration.none,
    );
  }
  return GoogleFonts.inter(
    fontSize: fontSize,
    fontWeight: weight,
    color: color,
    height: height,
    letterSpacing: letterSpacing,
    decoration: TextDecoration.none,
  );
}

TextTheme _cupertinoTextTheme(TextTheme base, {required Color color}) {
  if (!_appleSystemFont) {
    return GoogleFonts.interTextTheme(base).apply(
      bodyColor: color,
      displayColor: color,
    );
  }
  TextStyle face(TextStyle? style) {
    final resolved = style ?? const TextStyle();
    final size = resolved.fontSize ?? 14;
    return resolved.copyWith(
      fontFamily: size >= 20 ? cupertinoDisplayFamily : cupertinoTextFamily,
      color: color,
      decoration: TextDecoration.none,
    );
  }

  return TextTheme(
    displayLarge: face(base.displayLarge),
    displayMedium: face(base.displayMedium),
    displaySmall: face(base.displaySmall),
    headlineLarge: face(base.headlineLarge),
    headlineMedium: face(base.headlineMedium),
    headlineSmall: face(base.headlineSmall),
    titleLarge: face(base.titleLarge),
    titleMedium: face(base.titleMedium),
    titleSmall: face(base.titleSmall),
    bodyLarge: face(base.bodyLarge),
    bodyMedium: face(base.bodyMedium),
    bodySmall: face(base.bodySmall),
    labelLarge: face(base.labelLarge),
    labelMedium: face(base.labelMedium),
    labelSmall: face(base.labelSmall),
  );
}

/// Material 3 / Material You — [ColorScheme.fromSeed], Android 12+ dynamic color,
/// iPhone Cupertino type, tonal surfaces, [NavigationBar] & [FilledButton] defaults.
class AppTheme {
  AppTheme._();

  static ThemeData light(Color accent, [ColorScheme? _]) =>
      _theme(_colorScheme(accent, Brightness.light));

  /// [amoledBlack]: true black scaffold/nav in dark mode (OLED).
  static ThemeData dark(
    Color accent,
    ColorScheme? _, {
    bool amoledBlack = false,
  }) => _theme(_colorScheme(accent, Brightness.dark), amoledBlack: amoledBlack);

  /// Brand ColorScheme: user accent as primary; mint secondary; periwinkle tertiary.
  /// Dark scaffold uses charcoal ops surfaces (not pure Material seed greys).
  static ColorScheme _colorScheme(Color accent, Brightness brightness) {
    final seed = ColorScheme.fromSeed(
      seedColor: accent,
      brightness: brightness,
      dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
    ).harmonized();

    if (brightness == Brightness.dark) {
      return seed.copyWith(
        primary: accent,
        onPrimary: AppColors.onAccent(accent),
        secondary: AppColors.mintDeep,
        onSecondary: AppColors.onAccent(AppColors.mintDeep),
        tertiary: AppColors.periwinkleDeep,
        onTertiary: AppColors.onAccent(AppColors.periwinkleDeep),
        surface: AppColors.matteDark,
        onSurface: AppColors.darkTextPrimary,
        onSurfaceVariant: AppColors.darkTextSecondary,
        surfaceContainerLowest: AppColors.pitchBlack,
        surfaceContainerLow: AppColors.darkSurface,
        surfaceContainer: AppColors.darkCard,
        surfaceContainerHigh: AppColors.darkSurfaceHigh,
        surfaceContainerHighest: AppColors.darkSurfaceHigh,
        outline: AppColors.darkBorder,
        outlineVariant: AppColors.darkBorder,
      );
    }

    return seed.copyWith(
      primary: accent,
      onPrimary: AppColors.onAccent(accent),
      secondary: AppColors.mintDeep,
      onSecondary: AppColors.onAccent(AppColors.mintDeep),
      tertiary: AppColors.periwinkleDeep,
      onTertiary: AppColors.onAccent(AppColors.periwinkleDeep),
      surface: AppColors.matteLight,
      onSurface: AppColors.textPrimary,
      onSurfaceVariant: AppColors.textSecondary,
      surfaceContainerLowest: AppColors.matteLight,
      surfaceContainerLow: const Color(0xFFEFE6D8),
      surfaceContainer: AppColors.card,
      surfaceContainerHigh: const Color(0xFFFFFBF5),
      surfaceContainerHighest: const Color(0xFFFFFBF5),
      outline: AppColors.border,
      outlineVariant: AppColors.divider,
    );
  }

  static ThemeData _theme(ColorScheme cs, {bool amoledBlack = false}) {
    final isDark = cs.brightness == Brightness.dark;
    final scaffoldBg = isDark
        ? (amoledBlack ? Colors.black : AppColors.matteDark)
        : AppColors.matteLight;

    final base = ThemeData(
      useMaterial3: true,
      colorScheme: cs,
      scaffoldBackgroundColor: scaffoldBg,
      splashFactory: InkRipple.splashFactory,
      splashColor: cs.primary.withValues(alpha: isDark ? 0.12 : 0.08),
      highlightColor: cs.primary.withValues(alpha: isDark ? 0.06 : 0.04),
      visualDensity: VisualDensity.standard,
      pageTransitionsTheme: AppPageTransitions.theme,
    );

    final textTheme = _cupertinoTextTheme(
      base.textTheme,
      color: cs.onSurface,
    );
    final primaryText = _cupertinoTextTheme(
      base.primaryTextTheme,
      color: cs.onPrimary,
    );

    TextStyle cupertino({
      double? fontSize,
      FontWeight? fontWeight,
      Color? color,
      double? height,
    }) => uiTextStyle(
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      height: height,
    );

    return base.copyWith(
      textTheme: textTheme,
      primaryTextTheme: primaryText,
      appBarTheme: AppBarTheme(
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        backgroundColor: scaffoldBg,
        foregroundColor: cs.onSurface,
        surfaceTintColor: amoledBlack ? Colors.transparent : cs.surfaceTint,
        titleTextStyle: cupertino(
          fontSize: AppTypography.screenTitleSize,
          fontWeight: FontWeight.w600,
          color: cs.onSurface,
        ),
        iconTheme: IconThemeData(color: cs.onSurface),
        systemOverlayStyle: isDark
            ? SystemUiOverlayStyle.light.copyWith(
                statusBarColor: Colors.transparent,
                systemNavigationBarColor: scaffoldBg,
                systemNavigationBarIconBrightness: Brightness.light,
              )
            : SystemUiOverlayStyle.dark.copyWith(
                statusBarColor: Colors.transparent,
                systemNavigationBarColor: scaffoldBg,
                systemNavigationBarIconBrightness: Brightness.dark,
              ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: AppSizes.navBarHeight,
        elevation: amoledBlack ? 0 : 1,
        shadowColor: Colors.transparent,
        backgroundColor: scaffoldBg,
        surfaceTintColor: amoledBlack ? Colors.transparent : cs.surfaceTint,
        // Primary-tinted pill reads clearly on light surfaces and on OLED black.
        indicatorColor: cs.primary.withValues(alpha: isDark ? 0.24 : 0.14),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return IconThemeData(color: cs.primary, size: 24);
          }
          return IconThemeData(
            color: cs.onSurface.withValues(alpha: isDark ? 0.72 : 0.58),
            size: 24,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final style = cupertino(fontSize: 12, fontWeight: FontWeight.w500);
          if (states.contains(WidgetState.selected)) {
            return style.copyWith(
              color: cs.primary,
              fontWeight: FontWeight.w600,
            );
          }
          return style.copyWith(
            color: cs.onSurface.withValues(alpha: isDark ? 0.78 : 0.62),
          );
        }),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: scaffoldBg,
        selectedItemColor: cs.primary,
        unselectedItemColor: cs.onSurface.withValues(
          alpha: isDark ? 0.72 : 0.58,
        ),
        type: BottomNavigationBarType.fixed,
        elevation: 0,
        selectedLabelStyle: cupertino(fontSize: 12, fontWeight: FontWeight.w600),
        unselectedLabelStyle: cupertino(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: cs.onSurface.withValues(alpha: isDark ? 0.78 : 0.62),
        ),
      ),
      cardTheme: CardThemeData(
        color: cs.surfaceContainerLow,
        elevation: 0,
        shadowColor: Colors.transparent,
        surfaceTintColor: cs.surfaceTint,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, AppSizes.buttonHeight),
          elevation: 0,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.sm,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          textStyle: cupertino(
            fontWeight: FontWeight.w600,
            fontSize: AppTypography.buttonSize,
          ),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          minimumSize: const Size(64, AppSizes.buttonHeight),
          elevation: 0,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.sm,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          textStyle: cupertino(
            fontWeight: FontWeight.w600,
            fontSize: AppTypography.buttonSize,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, AppSizes.buttonHeight),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.sm,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          side: BorderSide(color: cs.outline),
          textStyle: cupertino(
            fontWeight: FontWeight.w600,
            fontSize: AppTypography.buttonSize,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(48, AppSizes.buttonHeightSmall),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          textStyle: cupertino(
            fontWeight: FontWeight.w600,
            fontSize: AppTypography.buttonSize,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark
            ? Colors.white.withValues(alpha: 0.18)
            : Colors.white.withValues(alpha: 0.8),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(
            color: isDark
                ? Colors.white.withValues(alpha: 0.16)
                : AppColors.textPrimary.withValues(alpha: 0.08),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: cs.primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: cs.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: cs.error, width: 2),
        ),
        labelStyle: cupertino(
          fontSize: AppTypography.bodySmallSize,
          fontWeight: FontWeight.w500,
          color: cs.onSurfaceVariant,
        ),
        hintStyle: cupertino(
          fontSize: AppTypography.inputSize,
          fontWeight: FontWeight.w400,
          color: cs.onSurfaceVariant,
        ),
        floatingLabelStyle: cupertino(
          fontSize: AppTypography.bodySmallSize,
          fontWeight: FontWeight.w500,
          color: cs.primary,
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: cs.surfaceContainerHigh,
        elevation: 0,
        surfaceTintColor: cs.surfaceTint,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.xl),
        ),
        titleTextStyle: cupertino(
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: cs.onSurface,
        ),
        contentTextStyle: cupertino(
          fontSize: 14,
          fontWeight: FontWeight.w400,
          color: cs.onSurfaceVariant,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: cs.surfaceContainerHigh,
        elevation: 0,
        surfaceTintColor: cs.surfaceTint,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadius.xxl),
          ),
        ),
        dragHandleColor: cs.onSurfaceVariant.withValues(alpha: 0.35),
        showDragHandle: true,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: cs.inverseSurface,
        contentTextStyle: cupertino(
          fontSize: 14,
          fontWeight: FontWeight.w500,
          color: cs.onInverseSurface,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return cs.onPrimary;
          return cs.outline;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return cs.primary.withValues(alpha: 0.35);
          }
          return cs.surfaceContainerHighest;
        }),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: cs.primary,
        circularTrackColor: cs.primary.withValues(alpha: 0.2),
      ),
      dividerTheme: DividerThemeData(
        color: cs.outlineVariant.withValues(alpha: 0.45),
        thickness: 1,
        space: 1,
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(foregroundColor: cs.onSurfaceVariant),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: cs.surfaceContainerHigh,
        deleteIconColor: cs.onSurfaceVariant,
        labelStyle: cupertino(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: cs.onSurface,
        ),
        secondaryLabelStyle: cupertino(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: cs.onSurfaceVariant,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.pill),
          side: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.4)),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: cs.primary,
        foregroundColor: cs.onPrimary,
        elevation: 4,
        highlightElevation: 6,
        shape: const CircleBorder(),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: cs.primary,
        textColor: cs.onSurface,
        titleTextStyle: cupertino(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: cs.onSurface,
        ),
        subtitleTextStyle: cupertino(
          fontSize: 14,
          fontWeight: FontWeight.w400,
          color: cs.onSurfaceVariant,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.xs,
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
          ),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
          ),
          textStyle: WidgetStatePropertyAll(
            cupertino(fontWeight: FontWeight.w600, fontSize: 13),
          ),
        ),
      ),
    );
  }
}
