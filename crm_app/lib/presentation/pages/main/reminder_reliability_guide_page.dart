import 'package:flutter/foundation.dart'
    show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../core/services/attendance_reminder_controller.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../../core/theme/design_tokens.dart';
import '../../providers/notification_provider.dart';
import '../../providers/task_provider.dart';
import '../../widgets/crm_card.dart';
import '../../widgets/ops/ops.dart';
import '../../widgets/shift_reminders_android_card.dart';

/// In-app education: why reminders can be late on some phones and what to change
/// (battery / autostart / alarms). Paths vary slightly by OS version; labels may differ.
class ReminderReliabilityGuidePage extends ConsumerStatefulWidget {
  const ReminderReliabilityGuidePage({super.key});

  @override
  ConsumerState<ReminderReliabilityGuidePage> createState() =>
      _ReminderReliabilityGuidePageState();
}

class _ReminderReliabilityGuidePageState
    extends ConsumerState<ReminderReliabilityGuidePage> {
  String? _brand;

  static bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static bool get _isIos =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  Future<void> _rescheduleAfterExactAlarm(WidgetRef ref) async {
    final tasks = ref.read(tasksProvider).tasks;
    await ref.read(notificationSettingsProvider.notifier).rescheduleNotifications(tasks);
    await scheduleAttendanceReminders(ref.read);
  }

  @override
  Widget build(BuildContext context) {
    final textPrimary = AppThemeColors.textPrimaryColor(context);
    final textSecondary = AppThemeColors.textSecondaryColor(context);
    final primaryColor = Theme.of(context).colorScheme.primary;
    final onHero = AppColors.onWash(Theme.of(context).brightness);
    return OpsModuleScaffold(
      atmosphere: ModuleKind.utility,
      title: 'Reminder help',
      subtitle: 'Battery & alerts',
      heroLeading: IconButton(
        tooltip: 'Back',
        icon: Icon(Icons.arrow_back, color: onHero),
        onPressed: () => Navigator.pop(context),
      ),
      body: ListView(
        padding: AppThemeColors.pagePaddingAll,
        children: [
          CRMCard(
            child: Padding(
              padding: AppThemeColors.cardInsetPadding,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Quick checklist',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _checkRow(
                    textPrimary,
                    textSecondary,
                    '1. Notifications are allowed for this app (system settings + toggle in Notification Settings here).',
                  ),
                  _checkRow(
                    textPrimary,
                    textSecondary,
                    _isAndroid
                        ? '2. On Android 12+: Alarms & reminders (exact alarms) allowed — use “Shift reminders” below.'
                        : _isIos
                            ? '2. On iPhone: allow notifications and Background App Refresh; check Focus / Do Not Disturb (iOS section below).'
                            : '2. On Android 12+, allow Alarms & reminders for on-time shift alerts when using the Android app.',
                  ),
                  _checkRow(
                    textPrimary,
                    textSecondary,
                    '3. Turn off aggressive battery limits for this app (brand steps below).',
                  ),
                ],
              ),
            ),
          ),
          SizedBox(height: AppSpacing.md),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () async {
                await openAppSettings();
              },
              icon: const Icon(Icons.open_in_new, size: 20),
              label: const Text('Open system settings'),
            ),
          ),
          if (_isAndroid) ...[
            SizedBox(height: AppSpacing.md),
            ShiftRemindersAndroidCard(
              textPrimary: textPrimary,
              textSecondary: textSecondary,
              primaryColor: primaryColor,
              onChanged: () => _rescheduleAfterExactAlarm(ref),
            ),
          ],
          SizedBox(height: AppSpacing.lg),
          Text(
            'My phone brand',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Pick one brand. Menu names change with updates.',
            style: TextStyle(fontSize: 12, color: textSecondary),
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerLeft,
            child: MenuAnchor(
              builder: (context, controller, child) {
                return FilledButton.tonalIcon(
                  onPressed: () {
                    if (controller.isOpen) {
                      controller.close();
                    } else {
                      controller.open();
                    }
                  },
                  icon: const Icon(Icons.smartphone_outlined),
                  label: Text(_brand ?? 'My phone brand'),
                );
              },
              menuChildren: [
                for (final section in _brands())
                  MenuItemButton(
                    onPressed: () => setState(() => _brand = section.title),
                    child: Text(section.title),
                  ),
              ],
            ),
          ),
          if (_selectedBrand(textPrimary, textSecondary) != null) ...[
            SizedBox(height: AppSpacing.md),
            _selectedBrand(textPrimary, textSecondary)!,
          ],
          SizedBox(height: AppSpacing.xxl),
        ],
      ),
    );
  }

  Widget _checkRow(
    Color textPrimary,
    Color textSecondary,
    String text,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.check_circle_outline, size: 18, color: textSecondary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(fontSize: 13, height: 1.4, color: textPrimary),
            ),
          ),
        ],
      ),
    );
  }

  Widget? _selectedBrand(Color textPrimary, Color textSecondary) {
    final title = _brand;
    if (title == null) return null;
    _BrandSection? section;
    for (final item in _brands()) {
      if (item.title == title) {
        section = item;
        break;
      }
    }
    if (section == null) return null;
    return CRMCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            section.title,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            section.hint,
            style: TextStyle(fontSize: 12, color: textSecondary),
          ),
          const SizedBox(height: 12),
          numberedSteps(textPrimary, textSecondary, section.steps),
        ],
      ),
    );
  }

  List<_BrandSection> _brands() {
    return [
      _BrandSection(
        title: 'Samsung (One UI)',
        hint: 'Galaxy, Galaxy A/S/Z series',
        steps: [
          'Open Settings → Apps → find this CRM app.',
          'Tap Battery → choose Unrestricted (or “Optimized” → “Unrestricted”).',
          'Tap Notifications → ensure notifications are ON; show on Lock screen if you want.',
          'If you use Sleeping apps / Deep sleeping: remove this app from those lists.',
        ],
      ),
      _BrandSection(
        title: 'Xiaomi / Redmi / POCO (MIUI / HyperOS)',
        hint: 'Often needs Autostart + battery',
        steps: [
          'Open Security (or Phone Manager) → Permissions → Autostart → enable this app.',
          'Settings → Apps → Manage apps → this app → enable Autostart (and “Background activity” if shown).',
          'Settings → Battery → Battery saver / App battery saver → set this app to No restrictions.',
          'Settings → Notifications → App notifications → this app → allow all.',
        ],
      ),
      _BrandSection(
        title: 'OPPO / Realme / OnePlus (ColorOS / OxygenOS)',
        hint: 'Names vary by version',
        steps: [
          'Settings → Battery → Power saving settings → App battery management → this app → Don’t optimize / Allow background activity.',
          'Settings → Apps → App management → this app → enable Autostart / “Allow background activity”.',
          'Settings → Notifications → App notifications → this app → allow all categories.',
        ],
      ),
      _BrandSection(
        title: 'vivo',
        hint: 'Funtouch OS',
        steps: [
          'i Manager (or Settings) → App manager → Autostart → enable this app.',
          'Settings → Battery → High background power consumption → enable this app.',
          'Settings → Notifications → App notifications → this app → allow.',
        ],
      ),
      _BrandSection(
        title: 'Huawei / Honor',
        hint: 'EMUI / HarmonyOS',
        steps: [
          'Settings → Battery → App launch → this app → Manage manually → turn ON Auto-launch, Secondary launch, Run in background.',
          'Phone Manager → App launch → same toggles for this app.',
          'Settings → Apps → Apps → this app → Notifications → allow.',
        ],
      ),
      _BrandSection(
        title: 'Google Pixel & stock Android',
        hint: 'Usually fewer extra steps',
        steps: [
          'Settings → Apps → this app → Notifications → allow.',
          'Android 12+: use Alarms & reminders (Shift reminders card on this screen or Notification Settings).',
          'Settings → Apps → this app → Battery → Unrestricted if reminders are still delayed.',
        ],
      ),
      _BrandSection(
        title: 'Motorola, Nokia, Asus, Sony, other Android',
        hint: 'Similar ideas',
        steps: [
          'Settings → Apps → this app → Battery → Unrestricted / Not optimized.',
          'Settings → Apps → this app → Notifications → allow.',
          'Look for “Auto-start”, “Background activity”, or “Startup” in Settings search.',
        ],
      ),
      _BrandSection(
        title: 'iPhone (iOS)',
        hint: 'Fewer battery limits; Focus can block alerts',
        steps: [
          'Settings → Notifications → this app → Allow Notifications ON; enable Lock Screen and Banners.',
          'Settings → General → Background App Refresh → ON for this app (helps timely delivery).',
          'If Focus or Do Not Disturb is on, allow this app or disable Focus for work hours.',
        ],
      ),
    ];
  }
}

class _BrandSection {
  final String title;
  final String hint;
  final List<String> steps;

  _BrandSection({
    required this.title,
    required this.hint,
    required this.steps,
  });
}

/// Shared numbered list for brand steps.
Widget numberedSteps(
  Color textPrimary,
  Color textSecondary,
  List<String> steps,
) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (var i = 0; i < steps.length; i++) ...[
        if (i > 0) const SizedBox(height: 10),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 22,
              height: 22,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: textSecondary.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                '${i + 1}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: textPrimary,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                steps[i],
                style: TextStyle(
                  fontSize: 13,
                  height: 1.45,
                  color: textPrimary,
                ),
              ),
            ),
          ],
        ),
      ],
    ],
  );
}
