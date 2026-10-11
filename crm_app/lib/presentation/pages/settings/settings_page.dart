import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../../core/theme/design_tokens.dart';
import '../../providers/theme_provider.dart';
import '../../providers/accent_color_provider.dart';
import '../../providers/amoled_provider.dart';
import '../../widgets/crm_card.dart';
import '../../widgets/app_section_header.dart';
import '../../widgets/ops/ops.dart';
import '../../widgets/ops/ops_module_scaffold.dart';
import '../../widgets/premium_color_picker.dart';

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeProvider);
    final isDarkMode = themeMode == ThemeMode.dark;
    final accent = ref.watch(accentColorProvider);
    final amoledBlack = ref.watch(amoledDarkProvider);

    final textPrimary = AppThemeColors.textPrimaryColor(context);
    final textSecondary = AppThemeColors.textSecondaryColor(context);
    final textTertiary = AppThemeColors.textTertiaryColor(context);
    final primaryColor = Theme.of(context).colorScheme.primary;
    final onHero = AppColors.onWash(Theme.of(context).brightness);

    return OpsModuleScaffold(
      atmosphere: ModuleKind.settings,
      title: 'Settings',
      heroLeading: IconButton(
        tooltip: 'Back',
        icon: Icon(Icons.arrow_back, color: onHero),
        onPressed: () => Navigator.pop(context),
      ),
      body: ListView(
        padding: AppThemeColors.pagePaddingAll,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: AppThemeColors.heroSurface(context),
            child: const AppSectionHeader(
              title: 'Appearance',
              subtitle: 'Dark mode, OLED black, and accent color',
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          CRMCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildSettingItem(
                  context,
                  icon: Icons.dark_mode_outlined,
                  title: 'Dark mode',
                  textPrimary: textPrimary,
                  primaryColor: primaryColor,
                  trailing: Switch(
                    value: isDarkMode,
                    onChanged: (value) {
                      ref.read(themeProvider.notifier).toggleTheme();
                    },
                    activeThumbColor: primaryColor,
                  ),
                ),
                _buildSettingItem(
                  context,
                  icon: Icons.contrast,
                  title: 'OLED black',
                  textPrimary: textPrimary,
                  primaryColor: primaryColor,
                  trailing: Switch(
                    value: amoledBlack,
                    onChanged: isDarkMode
                        ? (value) => ref
                            .read(amoledDarkProvider.notifier)
                            .setEnabled(value)
                        : null,
                    activeThumbColor: primaryColor,
                  ),
                ),
                _buildSettingItem(
                  context,
                  icon: Icons.palette_outlined,
                  title: 'Accent',
                  textPrimary: textPrimary,
                  primaryColor: primaryColor,
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: accent,
                          border: Border.all(
                            color: AppThemeColors.borderColor(context),
                            width: 2,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: accent.withValues(alpha: 0.35),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Icon(Icons.chevron_right, color: textTertiary),
                    ],
                  ),
                  onTap: () async {
                    final recent = ref
                        .read(accentColorProvider.notifier)
                        .recentColors;
                    final picked = await showPremiumColorPicker(
                      context,
                      initialColor: accent,
                      recentColors: recent,
                    );
                    if (picked != null && context.mounted) {
                      await ref
                          .read(accentColorProvider.notifier)
                          .setAccent(picked);
                    }
                  },
                ),
                _buildSettingItem(
                  context,
                  icon: Icons.info_outline,
                  title: 'App version',
                  textPrimary: textPrimary,
                  primaryColor: primaryColor,
                  trailing: Text(
                    AppConstants.appVersion,
                    style: TextStyle(color: textSecondary, fontSize: 14),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSettingItem(
    BuildContext context, {
    required IconData icon,
    required String title,
    required Widget trailing,
    Color? textPrimary,
    Color? primaryColor,
    VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: Row(
          children: [
            AppThemeColors.iconChip(
              context,
              icon: icon,
              accent: primaryColor ?? Theme.of(context).colorScheme.primary,
              size: 36,
              iconSize: 18,
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  color:
                      textPrimary ?? Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ),
            trailing,
          ],
        ),
      ),
    );
  }
}
