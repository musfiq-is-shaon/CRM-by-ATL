import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../../core/theme/design_tokens.dart';
import '../../widgets/app_section_header.dart';
import '../../widgets/ops/ops.dart';
import '../../widgets/themed_panel.dart';

/// Help & Support — contact options and quick answers.
class HelpSupportPage extends StatelessWidget {
  const HelpSupportPage({super.key});

  static const List<({String title, String body})> _faqs = [
    (
      title: "I can't sign in",
      body:
          'Check your email and password. Use Forgot password on the login screen if needed. If your organization uses invited accounts, ask your admin to confirm your access.',
    ),
    (
      title: 'How do I change my password?',
      body:
          'Open More, then Change Password. Enter your current password, a new password, and confirm it. New passwords must be at least 6 characters.',
    ),
    (
      title: 'How do I update my profile?',
      body:
          'Open More → Profile, then tap Edit. You can change your name and phone there. Email and role are managed by an admin.',
    ),
    (
      title: 'How do I apply for leave?',
      body:
          'Open More → Leave. Review your requests, then apply. Choose the leave type, dates, and duration. Your manager or HR approves it based on your company process.',
    ),
    (
      title: 'Notifications not working',
      body:
          'On Android and iOS, allow notifications for this app in system settings. In the app, open More → Notifications and turn reminders on.',
    ),
    (
      title: 'Leave balances or attendance look wrong',
      body:
          "Balances and attendance depend on your company's HR settings and shift rules. Contact HR or your administrator if numbers don't match your records.",
    ),
    (
      title: 'Data feels slow or out of date',
      body:
          'Check your internet connection. Pull down on list screens to refresh. If a screen stays empty or errors, try again in a moment or sign out and sign back in.',
    ),
    (
      title: 'Where are tasks, contacts, and deals?',
      body:
          'Tasks, Sales, and Attendance are on the bottom navigation. Conveyance is the Trips tab. Contacts and companies are under More when your role allows.',
    ),
    (
      title: 'Who can see my data?',
      body:
          'Access follows your account role (for example user vs admin). Your organization sets policies; ask your administrator if you need access to a specific area.',
    ),
  ];

  Future<void> _openUri(BuildContext context, Uri uri) async {
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open link')),
        );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open link')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final textSecondary = AppThemeColors.textSecondaryColor(context);
    final mailto = Uri.parse(
      'mailto:${AppConstants.supportEmail}'
      '?subject=${Uri.encodeComponent('CRM mobile app - support')}',
    );
    final helpUrl = AppConstants.helpCenterUrl.trim();
    final hasHelpUrl = helpUrl.isNotEmpty;

    return OpsModuleScaffold(
      atmosphere: ModuleKind.utility,
      title: 'Help & Support',
      subtitle: 'Answers & contact',
      body: ListView(
        padding: AppThemeColors.pagePaddingAll,
        children: [
          ThemedPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Contact',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                ),
                const SizedBox(height: AppSpacing.sm),
                OpsListCard(
                  title: 'Email support',
                  subtitle: AppConstants.supportEmail,
                  leading: OpsListCard.iconChip(context, icon: Icons.email_outlined),
                  margin: EdgeInsets.zero,
                  onTap: () => _openUri(context, mailto),
                ),
                if (hasHelpUrl) ...[
                  Divider(height: 1, color: AppThemeColors.dividerColor(context)),
                  OpsListCard(
                    title: 'Help center',
                    subtitle: helpUrl,
                    leading: OpsListCard.iconChip(context, icon: Icons.menu_book_outlined),
                    margin: EdgeInsets.zero,
                    onTap: () => _openUri(context, Uri.parse(helpUrl)),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          AppSectionHeader(
            title: 'Common questions',
            subtitle: 'Tips for using the app.',
          ),
          const SizedBox(height: AppSpacing.sm),
          ThemedPanel(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (var i = 0; i < _faqs.length; i++) ...[
                  if (i > 0)
                    Divider(
                      height: 1,
                      color: AppThemeColors.dividerColor(context),
                    ),
                  ExpansionTile(
                    tilePadding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.xs,
                    ),
                    childrenPadding: const EdgeInsets.fromLTRB(
                      AppSpacing.md,
                      0,
                      AppSpacing.md,
                      AppSpacing.md,
                    ),
                    title: Text(_faqs[i].title),
                    children: [
                      Text(
                        _faqs[i].body,
                        style: TextStyle(
                          color: textSecondary,
                          height: 1.4,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Center(
            child: Text(
              'CRM mobile · ${AppConstants.appVersion}',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: textSecondary,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}
