import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../widgets/ops/ops.dart';
import '../../widgets/profile_overview_body.dart';

/// Dedicated profile screen (user + company). Also reachable from More → Profile.
class ProfilePage extends ConsumerWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final onHero = AppColors.onWash(Theme.of(context).brightness);

    return OpsModuleScaffold(
      atmosphere: ModuleKind.settings,
      title: 'Profile',
      heroLeading: IconButton(
        tooltip: 'Back',
        icon: Icon(Icons.arrow_back, color: onHero),
        onPressed: () => Navigator.pop(context),
      ),
      body: ListView(
        padding: AppThemeColors.pagePaddingAll,
        children: const [
          ProfileOverviewBody(),
        ],
      ),
    );
  }
}
