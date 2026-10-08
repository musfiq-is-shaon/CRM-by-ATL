import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../data/models/task_model.dart';
import '../../../core/services/attendance_reminder_controller.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../providers/notification_provider.dart';
import '../../providers/task_provider.dart';
import '../../widgets/crm_card.dart';
import '../../widgets/ops/ops.dart';
import 'reminder_reliability_guide_page.dart';
import '../../../core/theme/app_page_transitions.dart';

Future<void> _rescheduleTasksAndShiftAlerts(WidgetRef ref, List<Task> tasks) async {
  await ref.read(notificationSettingsProvider.notifier).rescheduleNotifications(tasks);
  await scheduleAttendanceReminders(ref.read);
}

class NotificationSettingsPage extends ConsumerWidget {
  const NotificationSettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(notificationSettingsProvider);
    final settingsNotifier = ref.read(notificationSettingsProvider.notifier);
    final tasksState = ref.watch(tasksProvider);

    final textPrimary = AppThemeColors.textPrimaryColor(context);
    final textSecondary = AppThemeColors.textSecondaryColor(context);
    final primaryColor = Theme.of(context).colorScheme.primary;
    final onHero = AppColors.onWash(Theme.of(context).brightness);

    Future<void> chooseLead(int days) async {
      if (!settings.enabled) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Turn on notifications above to use these options.'),
            ),
          );
        }
        return;
      }
      await settingsNotifier.setDaysBefore(days);
      await _rescheduleTasksAndShiftAlerts(ref, tasksState.tasks);
    }

    return OpsModuleScaffold(
      atmosphere: ModuleKind.utility,
      title: 'Notification settings',
      heroLeading: IconButton(
        tooltip: 'Back',
        icon: Icon(Icons.arrow_back, color: onHero),
        onPressed: () => Navigator.pop(context),
      ),
      body: ListView(
        padding: AppThemeColors.pagePaddingAll,
        children: [
          CRMCard(
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Enable notifications',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Turn this on to pick a lead time and allow the system prompt. Task deadlines and shift check-in alerts follow this switch.',
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.35,
                          color: textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Switch.adaptive(
                  value: settings.enabled,
                  onChanged: (value) async {
                    await settingsNotifier.setEnabled(value);
                    await _rescheduleTasksAndShiftAlerts(
                      ref,
                      tasksState.tasks,
                    );
                  },
                  activeThumbColor: primaryColor,
                ),
              ],
            ),
          ),
          SizedBox(height: AppThemeColors.sectionGap),
          OpsChoiceTiles<int>(
            value: settings.daysBefore,
            onChanged: chooseLead,
            items: const [
              OpsChoiceItem(
                value: 0,
                label: 'Due date',
                subtitle: 'Notify on the day the task is due',
              ),
              OpsChoiceItem(
                value: 1,
                label: '1 day',
                subtitle: 'One day before the due date',
              ),
              OpsChoiceItem(
                value: 3,
                label: '3 days',
                subtitle: 'Three days before the due date',
              ),
              OpsChoiceItem(
                value: 7,
                label: '7 days',
                subtitle: 'One week before the due date',
              ),
            ],
          ),
          SizedBox(height: AppThemeColors.sectionGap),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () async {
                if (!settings.enabled) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Turn on notifications first, then allow alerts when the system asks.',
                        ),
                        duration: Duration(seconds: 3),
                      ),
                    );
                  }
                  return;
                }
                final notificationService = NotificationService();
                await notificationService.initialize();
                final ok = await notificationService.requestPermissions();
                if (!context.mounted) return;
                if (!ok) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Notifications are not allowed for this app yet. Enable them in system Settings, then try again.',
                      ),
                      duration: Duration(seconds: 4),
                    ),
                  );
                  return;
                }
                await notificationService.sendTestNotification();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Test notification sent!'),
                      duration: Duration(seconds: 2),
                    ),
                  );
                }
              },
              icon: const Icon(Icons.notifications_active),
              label: const Text('Test notification'),
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryColor,
                foregroundColor: Theme.of(context).colorScheme.onPrimary,
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
          SizedBox(height: AppThemeColors.sectionGap),
          CRMCard(
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () {
                  Navigator.push(
                    context,
                    AppPageRoute<void>(
                      builder: (context) =>
                          const ReminderReliabilityGuidePage(),
                    ),
                  );
                },
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: AppThemeColors.cardInsetPadding,
                  child: Row(
                    children: [
                      Icon(
                        Icons.smartphone_outlined,
                        color: primaryColor,
                        size: 22,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Reminders late or missing?',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: textPrimary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Open the reminder help guide',
                              style: TextStyle(
                                fontSize: 12,
                                color: textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right, color: textSecondary),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
