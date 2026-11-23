import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/rbac_page_keys.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../../core/theme/design_tokens.dart';
import '../../../core/theme/app_page_transitions.dart';
import '../../providers/auth_provider.dart';
import '../../providers/shift_provider.dart';
import '../../providers/rbac_provider.dart';
import '../../providers/notifications_provider.dart';
import '../../widgets/app_menu_tile.dart';
import '../../widgets/app_semantic_pill.dart';
import '../../widgets/avatar_widget.dart';
import '../../widgets/crm_card.dart';
import '../../widgets/ops/ops.dart';
import '../companies/companies_list_page.dart';
import '../contacts/contacts_list_page.dart';
import '../sales/deals_page.dart';
import '../settings/change_password_page.dart';
import '../settings/settings_page.dart';
import 'notification_settings_page.dart';
import 'help_support_page.dart';
import '../approvals/approvals_page.dart';
import '../attendance/attendance_hub_page.dart';
import '../leave/leave_list_page.dart';
import '../profile/profile_page.dart';

class MorePage extends ConsumerWidget {
  const MorePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authProvider);
    final user = authState.user;
    final shiftAsync = ref.watch(userProfileShiftProvider);
    final me = ref.watch(rbacMeProvider);
    final showContacts = me?.canNavContacts ?? false;
    final showCompanies = me?.canNavCompanies ?? false;
    final jwtGlobalAdmin = user?.isAdmin ?? false;
    final showSales = jwtGlobalAdmin || (me?.hasNav(RbacPageKey.sales) ?? false);
    final showApprovals = me?.canNavApprovals ?? false;
    final showAttendance = jwtGlobalAdmin ||
        (me != null &&
            (me.hasNav(RbacPageKey.attendance) || me.hasNav(RbacPageKey.hr)));
    final showLeave =
        jwtGlobalAdmin || (me?.hasNav(RbacPageKey.leaves) ?? false);

    final textTertiary = AppThemeColors.textTertiaryColor(context);
    final cs = Theme.of(context).colorScheme;
    final errorColor = cs.error;
    final light = Theme.of(context).brightness == Brightness.light;
    final moreGrey = const Color(0xFFB0A8C4);

    return OpsModuleScaffold(
      atmosphere: ModuleKind.settings,
      title: 'More',
      subtitle: 'Workspace & account',
      blurScrollEdge: true,
      heroBottom: _MoreProfileCard(
        name: user?.name ?? 'User',
        email: user?.email ?? '',
        role: (user?.role ?? 'user').toUpperCase(),
        shiftLine: shiftAsync.maybeWhen(
          data: (w) => w?.timingDisplayLine.trim() ?? '',
          orElse: () => '',
        ),
        onTap: () {
          Navigator.push(
            context,
            AppPageRoute(builder: (context) => const ProfilePage()),
          );
        },
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.pagePadding,
          AppSpacing.xl,
          AppSpacing.pagePadding,
          120,
        ),
        children: [
          AppMenuSection(
            title: 'Management',
            children: [
              if (showSales)
                OpsListCard(
                  title: 'Sales',
                  subtitle: 'Funnel and deals',
                  leading: OpsListCard.iconChip(
                    context,
                    icon: Icons.handshake_outlined,
                    color: light ? moreGrey : cs.primary,
                  ),
                  onTap: () => Navigator.push(
                    context,
                    AppPageRoute(builder: (_) => const DealsPage()),
                  ),
                ),
              if (showApprovals)
                OpsListCard(
                  title: 'Approvals',
                  subtitle: 'Quote, Invoice, Bill, and PO',
                  leading: OpsListCard.iconChip(
                    context,
                    icon: Icons.fact_check_outlined,
                    color: light ? moreGrey : cs.primary,
                  ),
                  onTap: () => Navigator.push(
                    context,
                    AppPageRoute(builder: (_) => const ApprovalsPage()),
                  ),
                ),
              if (showContacts)
                OpsListCard(
                  title: 'Contacts',
                  subtitle: 'People',
                  leading: OpsListCard.iconChip(
                    context,
                    icon: Icons.people_outline,
                    color: light ? moreGrey : cs.tertiary,
                  ),
                  onTap: () => Navigator.push(
                    context,
                    AppPageRoute(builder: (_) => const ContactsListPage()),
                  ),
                ),
              if (showCompanies)
                OpsListCard(
                  title: 'Companies',
                  subtitle: 'Accounts',
                  leading: OpsListCard.iconChip(
                    context,
                    icon: Icons.business_outlined,
                    color: light ? moreGrey : cs.secondary,
                  ),
                  onTap: () => Navigator.push(
                    context,
                    AppPageRoute(builder: (_) => const CompaniesListPage()),
                  ),
                ),
              if (showAttendance)
                OpsListCard(
                  title: 'Attendance',
                  subtitle: 'Today and history',
                  leading: OpsListCard.iconChip(
                    context,
                    icon: Icons.access_time_outlined,
                    color: light ? moreGrey : cs.secondary,
                  ),
                  onTap: () => Navigator.push(
                    context,
                    AppPageRoute(builder: (_) => const AttendanceHubPage()),
                  ),
                ),
              if (showLeave)
                OpsListCard(
                  title: 'Leave',
                  subtitle: 'Requests and balances',
                  leading: OpsListCard.iconChip(
                    context,
                    icon: Icons.event_note_outlined,
                    color: light ? moreGrey : cs.secondary,
                  ),
                  onTap: () => Navigator.push(
                    context,
                    AppPageRoute(builder: (_) => const LeaveListPage()),
                  ),
                ),
              OpsListCard(
                title: 'Settings',
                subtitle: 'Appearance',
                leading: OpsListCard.iconChip(
                  context,
                  icon: Icons.settings_outlined,
                ),
                onTap: () => Navigator.push(
                  context,
                  AppPageRoute(builder: (_) => const SettingsPage()),
                ),
              ),
            ],
          ),
          SizedBox(height: AppThemeColors.sectionGap),
          AppMenuSection(
            title: 'Account',
            children: [
              OpsListCard(
                title: 'Change password',
                leading: OpsListCard.iconChip(
                  context,
                  icon: Icons.lock_outline,
                ),
                onTap: () => Navigator.push(
                  context,
                  AppPageRoute(
                    builder: (_) => const ChangePasswordPage(),
                  ),
                ),
              ),
              OpsListCard(
                title: 'Notification settings',
                leading: OpsListCard.iconChip(
                  context,
                  icon: Icons.notifications_outlined,
                  color: light ? moreGrey : cs.tertiary,
                ),
                onTap: () => Navigator.push(
                  context,
                  AppPageRoute(
                    builder: (_) => const NotificationSettingsPage(),
                  ),
                ),
              ),
              OpsListCard(
                title: 'Help',
                leading: OpsListCard.iconChip(
                  context,
                  icon: Icons.help_outline,
                  color: light ? moreGrey : cs.tertiary,
                ),
                onTap: () => Navigator.push(
                  context,
                  AppPageRoute(builder: (_) => const HelpSupportPage()),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          Center(
            child: Text(
              'Version 1.2.3',
              style: TextStyle(fontSize: 12, color: textTertiary),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Center(
            child: TextButton(
              onPressed: () async {
                final confirmed = await showOpsConfirmDialog(
                  context: context,
                  title: 'Logout',
                  message: 'Are you sure you want to logout?',
                  confirmLabel: 'Logout',
                  isDestructive: true,
                );
                if (confirmed == true) {
                  await ref.read(authProvider.notifier).logout();
                  ref.invalidate(notificationsProvider);
                }
              },
              child: Text(
                'Logout',
                style: TextStyle(
                  color: errorColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          Center(
            child: TextButton(
              onPressed: () async {
                final confirmed = await showOpsConfirmDialog(
                  context: context,
                  title: 'Delete Account',
                  message:
                      'This action cannot be undone!\n\nDeleting your account will:\n• Remove all your data permanently\n• Deactivate your account\n• You will be logged out',
                  confirmLabel: 'Delete Account',
                  isDestructive: true,
                );
                if (confirmed == true) {
                  await ref.read(authProvider.notifier).deleteAccount();
                  ref.invalidate(notificationsProvider);
                }
              },
              child: Text(
                'Delete account',
                style: TextStyle(
                  color: errorColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MoreProfileCard extends StatelessWidget {
  const _MoreProfileCard({
    required this.name,
    required this.email,
    required this.role,
    required this.shiftLine,
    required this.onTap,
  });

  final String name;
  final String email;
  final String role;
  final String shiftLine;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final title = ModuleCardFace.title(dark);
    final subtitle = ModuleCardFace.subtitle(dark);
    return CRMCard(
      backgroundColor: ModuleCardFace.face(ModuleKind.settings, dark),
      onTap: onTap,
      margin: EdgeInsets.zero,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          AvatarWidget(name: name, size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: title,
                    fontWeight: FontWeight.w600,
                    fontSize: 16,
                  ),
                ),
                if (email.isNotEmpty)
                  Text(
                    email,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: subtitle, fontSize: 12),
                  ),
                if (shiftLine.isNotEmpty)
                  Text(
                    shiftLine,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: subtitle, fontSize: 12),
                  ),
                const SizedBox(height: 6),
                AppSemanticPill(label: role, tone: AppSemanticTone.info),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: title),
        ],
      ),
    );
  }
}
