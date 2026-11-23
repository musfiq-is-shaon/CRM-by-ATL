import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/design_tokens.dart';
import '../../../core/utils/friendly_error_message.dart';
import '../../providers/lunch_provider.dart';
import '../../widgets/loading_widget.dart';
import '../../widgets/ops/ops.dart';
import 'lunch_employees_page.dart';
import 'lunch_my_lunch_page.dart';
import 'lunch_order_summary_page.dart';
import 'lunch_poll_form_page.dart';
import 'lunch_polls_admin_page.dart';
import 'lunch_settings_page.dart';
import 'lunch_ui_helpers.dart';

/// Builds [child] only after its tab has been selected at least once.
class _DeferredTabLoad extends StatefulWidget {
  const _DeferredTabLoad({
    required this.active,
    required this.child,
  });

  final bool active;
  final Widget child;

  @override
  State<_DeferredTabLoad> createState() => _DeferredTabLoadState();
}

class _DeferredTabLoadState extends State<_DeferredTabLoad> {
  bool _mounted = false;

  @override
  Widget build(BuildContext context) {
    if (widget.active) _mounted = true;
    // Inactive unmounted tabs must be zero-size — IndexedStack sizes to the
    // largest child and a tall skeleton bloated the lunch hub.
    if (!_mounted) {
      if (!widget.active) return const SizedBox.shrink();
      return const Padding(
        padding: EdgeInsets.all(AppSpacing.md),
        child: ListSkeletonLoader(itemCount: 3, shrinkWrap: true),
      );
    }
    return widget.child;
  }
}

class LunchHubPage extends ConsumerStatefulWidget {
  const LunchHubPage({super.key});

  @override
  ConsumerState<LunchHubPage> createState() => _LunchHubPageState();
}

class _LunchHubPageState extends ConsumerState<LunchHubPage>
    with TickerProviderStateMixin {
  TabController? _tabs;
  int? _lastTabIndex;

  void _onTabChanged() {
    if (_tabs == null || _tabs!.indexIsChanging) return;
    final idx = _tabs!.index;
    if (idx == 0 && _lastTabIndex != null && _lastTabIndex != 0) {
      ref.read(lunchProvider.notifier).refreshTodayPollsIfStale();
    }
    _lastTabIndex = idx;
    setState(() {});
  }

  void _syncTabController(int length) {
    if (_tabs != null && _tabs!.length == length) return;
    final previous = _tabs?.index ?? 0;
    _tabs?.removeListener(_onTabChanged);
    _tabs?.dispose();
    _tabs = TabController(
      length: length,
      vsync: this,
      initialIndex: previous.clamp(0, length - 1),
    )..addListener(_onTabChanged);
    _lastTabIndex = _tabs!.index;
  }

  @override
  void dispose() {
    _tabs?.removeListener(_onTabChanged);
    _tabs?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isAdmin = ref.watch(lunchAdminProvider);
    const adminTabCount = 5;
    _syncTabController(isAdmin ? adminTabCount : 1);

    if (!isAdmin) {
      return OpsModuleScaffold(
        atmosphere: ModuleKind.lunch,
        title: 'Lunch',
        subtitle: "Today's order",
        body: const LunchMyLunchPage(embedded: true),
      );
    }

    final tabIndex = _tabs!.index;
    final tabInk = ModuleAtmosphere.pageInk(
      ModuleKind.lunch,
      Theme.of(context).brightness,
    );
    final onHero = ModuleAtmosphere.of(
      ModuleKind.lunch,
      scheme: Theme.of(context).colorScheme,
    ).onHero;
    final summary = ref.watch(lunchProvider.select((s) => s.orderSummary));

    return OpsModuleScaffold(
      atmosphere: ModuleKind.lunch,
      title: 'Lunch',
      subtitle: 'Orders, polls & settings',
      heroTrailing: tabIndex != 2 || summary == null
          ? null
          : IconButton(
              tooltip: 'Export PDF',
              icon: Icon(Icons.picture_as_pdf_outlined, color: onHero),
              onPressed: () async {
                try {
                  await exportLunchOrderSummaryPdf(summary);
                } catch (e) {
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(friendlyErrorMessage(e))),
                  );
                }
              },
            ),
      heroBottom: TabBar(
        controller: _tabs!,
        isScrollable: false,
        labelPadding: const EdgeInsets.symmetric(horizontal: 2),
        padding: EdgeInsets.zero,
        labelColor: tabInk,
        unselectedLabelColor: tabInk.withValues(alpha: 0.58),
        indicatorColor: tabInk,
        indicatorSize: TabBarIndicatorSize.tab,
        labelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        unselectedLabelStyle: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w500,
        ),
        tabs: [
          for (final label in const [
            'My Lunch',
            'Polls',
            'Summary',
            'Balances',
            'Settings',
          ])
            Tab(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(label),
              ),
            ),
        ],
      ),
      fabTooltip: 'Create poll',
      fabHeroTag: 'lunch-create-poll',
      onFabPressed: tabIndex == 1
          ? () async {
              final saved = await showLunchPollFormSheet(context, ref);
              if (!saved || !context.mounted) return;
              final now = DateTime.now();
              await ref.read(lunchProvider.notifier).loadAdminPolls(
                    from: now.subtract(const Duration(days: 30)),
                    to: now.add(const Duration(days: 7)),
                  );
            }
          : null,
      body: IndexedStack(
        index: tabIndex,
        children: [
          const LunchMyLunchPage(embedded: true),
          _DeferredTabLoad(
            active: tabIndex == 1,
            child: const LunchPollsAdminPage(embedded: true),
          ),
          _DeferredTabLoad(
            active: tabIndex == 2,
            child: const LunchOrderSummaryPage(embedded: true),
          ),
          _DeferredTabLoad(
            active: tabIndex == 3,
            child: const LunchEmployeesPage(embedded: true),
          ),
          _DeferredTabLoad(
            active: tabIndex == 4,
            child: const LunchSettingsPage(embedded: true),
          ),
        ],
      ),
    );
  }
}
