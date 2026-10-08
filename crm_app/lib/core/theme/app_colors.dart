import 'package:flutter/material.dart';

/// Brand palette for the ops-dashboard design language (coral / mint / periwinkle / yellow).
class AppColors {
  AppColors._();

  // Brand accents (reference boards)
  static const Color coral = Color(0xFFFF6B5B);
  static const Color coralDark = Color(0xFFE85A4A);
  static const Color mint = Color(0xFF7DDBB5);
  static const Color mintDeep = Color(0xFF34A37C);
  static const Color periwinkle = Color(0xFF9B8AF5);
  static const Color periwinkleDeep = Color(0xFF7C6CF0);
  static const Color amber = Color(0xFFF5C84C);

  // Default primary = coral (actions / FABs)
  static const Color primary = coral;
  static const Color primaryDark = coralDark;
  static const Color primaryLight = Color(0xFFFF8A7D);

  static const Color secondary = mintDeep;
  static const Color accent = periwinkleDeep;

  static const Color warning = amber;
  static const Color error = Color(0xFFE85D5D);
  static const Color success = mintDeep;
  static const Color info = Color(0xFF5B8AEE);

  // Light — More-page grey
  static const Color background = Color(0xFFE8E4EE);
  static const Color surface = Color(0xFFFFFBF5);
  static const Color card = Color(0xFFFFFBF5);
  static const Color textPrimary = Color(0xFF1C1814);
  static const Color textSecondary = Color(0xFF5E564C);
  static const Color textTertiary = Color(0xFF8A8176);
  static const Color textOnPrimary = Color(0xFF1C1814);
  static const Color border = Color(0xFFE4D8C8);
  static const Color divider = Color(0xFFEFE6D8);

  /// Shared matte field for the opening screen and every page.
  /// Light is the grey previously used on More (`#E8E4EE`).
  static const Color matteLight = Color(0xFFE8E4EE);
  static const Color matteDark = Color(0xFF141311);

  // Dark — premium charcoal
  static const Color pitchBlack = Color(0xFF0C0B0A);
  static const Color charcoal = Color(0xFF141311);
  static const Color darkSurface = Color(0xFF1A1816);
  static const Color darkSurfaceHigh = Color(0xFF2A2724);
  static const Color darkCard = Color(0xFF22201C);
  static const Color darkTextPrimary = Color(0xFFF6F1E8);
  static const Color darkTextSecondary = Color(0xFFC9C2B6);
  static const Color darkTextTertiary = Color(0xFF8A8378);
  static const Color darkTextOnPrimary = Color(0xFF1C1814);
  static const Color darkBorder = Color(0xFF3A3632);
  static const Color darkDivider = Color(0xFF2A2724);

  // Sales / task semantics
  static const Color hot = coral;
  static const Color warm = amber;
  static const Color cold = Color(0xFF5B8AEE);

  static const Color lead = periwinkle;
  static const Color prospect = periwinkleDeep;
  static const Color proposal = Color(0xFF2EB8D4);
  static const Color negotiation = amber;
  static const Color closed = mintDeep;
  static const Color closedWon = mintDeep;
  static const Color closedLost = coral;
  static const Color disqualified = Color(0xFF6B7280);

  static const Color taskPending = amber;
  static const Color taskInProgress = Color(0xFF5B8AEE);
  static const Color taskCompleted = mintDeep;
  static const Color taskCancelled = Color(0xFF6B7280);

  /// Curated accent presets (settings picker).
  static const List<Color> accentPresets = [
    coral,
    mintDeep,
    periwinkleDeep,
    amber,
    Color(0xFF5B8AEE),
    Color(0xFFFF8A7D),
    Color(0xFF2EB8D4),
    Color(0xFFE85D5D),
  ];

  static Color onAccent(Color accent) {
    final l = accent.computeLuminance();
    return l > 0.45 ? const Color(0xFF0A0A0C) : const Color(0xFFFFFFFF);
  }

  /// Icons and titles that sit on the page wash.
  static Color onWash(Brightness brightness) {
    return brightness == Brightness.dark ? darkTextPrimary : textPrimary;
  }
}
