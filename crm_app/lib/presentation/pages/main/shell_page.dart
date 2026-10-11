import 'dart:async';

import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_page_transitions.dart';
import '../../../core/constants/rbac_page_keys.dart';
import '../../providers/attendance_provider.dart';
import '../../providers/dashboard_live_location_provider.dart';
import '../../providers/dashboard_weather_provider.dart';
import '../../providers/contact_provider.dart';
import '../../providers/notifications_provider.dart';
import '../../providers/rbac_prefetch.dart';
import '../../providers/rbac_provider.dart'
    show rbacProvider, RbacState, RbacLoadStatus, rbacAccessDigestProvider;
import '../../providers/auth_provider.dart';
import '../../providers/lunch_provider.dart';
import '../../providers/sale_provider.dart';
import '../../providers/shift_provider.dart';
import '../../providers/task_provider.dart';
import '../attendance/attendance_hub_page.dart';
import '../dashboard/dashboard_page.dart';
import '../expenses/expenses_list_page.dart';
import '../lunch/lunch_hub_page.dart';
import '../../widgets/offline_banner.dart';
import '../../widgets/floating_pill_nav.dart';
import '../../widgets/app_motion.dart';
import '../../../core/theme/design_tokens.dart';
import 'more_page.dart';

final selectedTabProvider = StateProvider<int>((ref) => 0);

/// Which shell tabs have had data loaded at least once (by tab id).
final loadedTabsProvider = StateProvider<Set<String>>((ref) => {});

/// Keeps each shell tab’s subtree alive when paged off-screen (parity with former [IndexedStack]).
class _KeepAliveShellTab extends StatefulWidget {
  const _KeepAliveShellTab({required this.child});

  final Widget child;

  @override
  State<_KeepAliveShellTab> createState() => _KeepAliveShellTabState();
}

class _KeepAliveShellTabState extends State<_KeepAliveShellTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

class ShellPage extends ConsumerStatefulWidget {
  const ShellPage({super.key});

  @override
  ConsumerState<ShellPage> createState() => _ShellPageState();
}

class _ShellPageState extends ConsumerState<ShellPage>
    with WidgetsBindingObserver {
  static const _kDashboard = 'dashboard';
  static const _kAttendance = 'attendance';
  static const _kLunch = 'lunch';
  static const _kExpenses = 'expenses';
  static const _kMore = 'more';

  Timer? _rbacForegroundPollTimer;

  /// Swipe between tabs (aligned with [tabIds] order).
  PageController? _pageController;
  String? _pageControllerTabKey;

  final GlobalKey _bottomNavBarKey = GlobalKey();

  /// User is sliding along the bottom nav (show range highlight).
  bool _navBarDragging = false;

  /// Navbar preview while dragging — updates immediately; [PageView] follows on release.
  int? _navBarPreviewIndex;

  /// Avoid rebuilding shell tab children when only unrelated providers change.
  String? _tabPagesCacheKey;
  List<Widget>? _tabPagesCache;

  void _disposePageController() {
    _pageController?.dispose();
    _pageController = null;
    _pageControllerTabKey = null;
  }

  void _ensurePageController(List<String> tabIds, int selectedTab) {
    final key = tabIds.join('|');
    if (_pageControllerTabKey == key && _pageController != null) return;
    _pageController?.dispose();
    _pageControllerTabKey = key;
    _pageController = PageController(
      initialPage: selectedTab.clamp(0, tabIds.length - 1),
    );
  }

  ScrollPhysics get _tabSwipePhysics {
    // iOS: bouncy overscroll; Android: standard clamped paging.
    final parent = defaultTargetPlatform == TargetPlatform.iOS
        ? const BouncingScrollPhysics()
        : const ClampingScrollPhysics();
    return PageScrollPhysics(parent: parent);
  }

  /// Commits the active tab (provider + loads). Used when the [PageView] lands on a page.
  void _commitTab(List<String> tabIds, int index) {
    final clamped = index.clamp(0, tabIds.length - 1);
    // Dismiss IME when switching tabs (e.g. Tasks search still focused under More).
    FocusManager.instance.primaryFocus?.unfocus();
    if (ref.read(selectedTabProvider) != clamped) {
      ref.read(selectedTabProvider.notifier).state = clamped;
    }
    _loadTabData(tabIds, clamped);
  }

  /// Updates navbar preview from finger x only — does not move [PageView].
  void _updateNavBarPreviewFromDrag(DragUpdateDetails details, int tabCount) {
    final box =
        _bottomNavBarKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final local = box.globalToLocal(details.globalPosition);
    final dx = local.dx.clamp(0.0, box.size.width);
    final cellW = box.size.width / tabCount;
    final i = (dx / cellW).floor().clamp(0, tabCount - 1);
    if (_navBarPreviewIndex != i) {
      setState(() {
        _navBarPreviewIndex = i;
      });
    }
  }

  /// After releasing the nav-bar drag, jump [PageView] to [targetIndex] (same as
  /// tap — no scrolling through pages in between). Navbar pill still settles via
  /// [AnimatedPositioned].
  void _jumpPageToNavPreview(int targetIndex, int tabCount) {
    final target = targetIndex.clamp(0, tabCount - 1);
    _goToPage(target);
    if (!mounted) return;
    setState(() {
      _navBarPreviewIndex = null;
    });
  }

  /// Page index from pixels. [PageController.page] throws while two views share it.
  double? _pageFromPosition(ScrollPosition position) {
    if (!position.hasPixels ||
        !position.hasViewportDimension ||
        position.viewportDimension <= 0) {
      return null;
    }
    return position.pixels / position.viewportDimension;
  }

  double? _visiblePage(PageController? c) {
    if (c == null || !c.hasClients) return null;
    double? page;
    for (final position in c.positions) {
      final value = _pageFromPosition(position);
      if (value != null) page = value;
    }
    return page;
  }

  void _animateAttachedPages(int target) {
    final c = _pageController;
    if (c == null || !c.hasClients) return;
    for (final position in c.positions.toList()) {
      if (!position.hasViewportDimension || position.viewportDimension <= 0) {
        continue;
      }
      final current = _pageFromPosition(position);
      if (current != null && current.round() == target) continue;
      position.animateTo(
        target * position.viewportDimension,
        duration: AppMotion.page,
        curve: Curves.easeInOutCubic,
      );
    }
  }

  void _jumpAttachedPages(int target) {
    final c = _pageController;
    if (c == null || !c.hasClients) return;
    for (final position in c.positions.toList()) {
      if (!position.hasViewportDimension || position.viewportDimension <= 0) {
        continue;
      }
      position.jumpTo(target * position.viewportDimension);
    }
  }

  void _switchToTab(int index, List<String> tabIds, int currentSelected) {
    final clamped = index.clamp(0, tabIds.length - 1);
    FocusManager.instance.primaryFocus?.unfocus();
    if (_navBarPreviewIndex != null) {
      setState(() {
        _navBarPreviewIndex = null;
      });
    }
    final currentPage = _visiblePage(_pageController);
    if (currentPage != null) {
      if (currentPage.round() == clamped) return;
    } else if (clamped == currentSelected) {
      return;
    }
    _goToPage(clamped);
  }

  void _goToPage(int target) {
    _animateAttachedPages(target);
  }

  void _onNavBarHorizontalDragStart(
    DragStartDetails details,
    int tabCount,
    int selectedTab,
  ) {
    final box =
        _bottomNavBarKey.currentContext?.findRenderObject() as RenderBox?;
    var anchor = (_visiblePage(_pageController)?.round() ?? selectedTab).clamp(
      0,
      tabCount - 1,
    );
    if (box != null && box.hasSize) {
      final local = box.globalToLocal(details.globalPosition);
      final dx = local.dx.clamp(0.0, box.size.width);
      final cellW = box.size.width / tabCount;
      anchor = (dx / cellW).floor().clamp(0, tabCount - 1);
    }
    setState(() {
      _navBarDragging = true;
      _navBarPreviewIndex = anchor;
    });
  }

  void _startRbacForegroundPolling() {
    _rbacForegroundPollTimer?.cancel();
    // Immediate tick so we are not idle until the first [periodic] fire.
    scheduleMicrotask(() {
      if (!mounted) return;
      ref.read(rbacProvider.notifier).load(silent: true);
    });
    _rbacForegroundPollTimer = Timer.periodic(
      AppConstants.rbacForegroundPollInterval,
      (_) {
        if (!mounted) return;
        ref.read(rbacProvider.notifier).load(silent: true);
      },
    );
  }

  void _stopRbacForegroundPolling() {
    _rbacForegroundPollTimer?.cancel();
    _rbacForegroundPollTimer = null;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(selectedTabProvider.notifier).state = 0;
      final rbac = ref.read(rbacProvider);
      final ids = _tabIds(rbac);
      _loadTabData(ids, 0);
      _startRbacForegroundPolling();
    });
  }

  @override
  void dispose() {
    _disposePageController();
    _stopRbacForegroundPolling();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
        _stopRbacForegroundPolling();
      case AppLifecycleState.resumed:
        _startRbacForegroundPolling();
        WidgetsBinding.instance.addPostFrameCallback((_) async {
          if (!mounted) return;
          // Permissions may change on the server while the app is backgrounded.
          await ref.read(rbacProvider.notifier).load(silent: true);
          if (!mounted) return;
          final rbac = ref.read(rbacProvider);
          final ids = _tabIds(rbac);
          final idx = ref.read(selectedTabProvider).clamp(0, ids.length - 1);
          _loadTabData(ids, idx);
        });
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
        break;
    }
  }

  List<String> _tabIds(RbacState rbac) {
    final me = rbac.me;
    final jwtGlobalAdmin = ref.read(authProvider).user?.isAdmin ?? false;
    final ids = <String>[_kDashboard];

    void addIf(bool condition, String id) {
      if (condition) ids.add(id);
    }

    final showAttendance = jwtGlobalAdmin ||
        (me != null &&
            (me.hasNav(RbacPageKey.attendance) || me.hasNav(RbacPageKey.hr)));
    final showLunch =
        jwtGlobalAdmin || (me != null && me.hasNav(RbacPageKey.lunch));
    final showExpenses =
        jwtGlobalAdmin || (me != null && me.hasNav(RbacPageKey.expenses));

    addIf(showAttendance, _kAttendance);
    addIf(showLunch, _kLunch);
    addIf(showExpenses, _kExpenses);

    ids.add(_kMore);
    return ids;
  }

  List<Widget> _tabPages(List<String> ids) {
    Widget pageFor(String id) {
      switch (id) {
        case _kDashboard:
          return DashboardPage();
        case _kAttendance:
          return const AttendanceHubPage();
        case _kLunch:
          return const LunchHubPage();
        case _kExpenses:
          return ExpensesListPage();
        case _kMore:
          return MorePage();
        default:
          return const SizedBox.shrink();
      }
    }

    return ids
        .map(
          (id) => KeyedSubtree(
            key: ValueKey<String>('shell_tab_$id'),
            child: _KeepAliveShellTab(child: pageFor(id)),
          ),
        )
        .toList();
  }

  /// Same tab order + ids → reuse widget list so [PageView] does not churn.
  List<Widget> _memoizedTabPages(List<String> ids) {
    final key = ids.join('|');
    if (_tabPagesCacheKey == key && _tabPagesCache != null) {
      return _tabPagesCache!;
    }
    _tabPagesCacheKey = key;
    _tabPagesCache = _tabPages(ids);
    return _tabPagesCache!;
  }

  List<_ShellNavItem> _shellNavItems(List<String> ids) {
    return ids.map((id) {
      switch (id) {
        case _kDashboard:
          return const _ShellNavItem(
            icon: Icons.dashboard_outlined,
            selectedIcon: Icons.dashboard,
            label: 'Dashboard',
          );
        case _kAttendance:
          return const _ShellNavItem(
            icon: Icons.access_time_outlined,
            selectedIcon: Icons.access_time_filled,
            label: 'Attendance',
          );
        case _kLunch:
          return const _ShellNavItem(
            icon: Icons.lunch_dining_outlined,
            selectedIcon: Icons.lunch_dining,
            label: 'Lunch',
          );
        case _kExpenses:
          return const _ShellNavItem(
            icon: Icons.receipt_long_outlined,
            selectedIcon: Icons.receipt_long,
            label: 'Conveyance',
          );
        case _kMore:
          return const _ShellNavItem(
            icon: Icons.menu_outlined,
            selectedIcon: Icons.menu,
            label: 'More',
          );
        default:
          return const _ShellNavItem(
            icon: Icons.circle_outlined,
            selectedIcon: Icons.circle_outlined,
            label: '',
          );
      }
    }).toList();
  }

  void _loadTabData(List<String> tabIds, int index) {
    if (index < 0 || index >= tabIds.length) return;
    final id = tabIds[index];
    final me = ref.read(rbacProvider).me;

    if (id == _kDashboard) {
      final tick = ref.read(dashboardVisitLiveLocationRefreshTickProvider);
      ref.read(dashboardVisitLiveLocationRefreshTickProvider.notifier).state =
          tick + 1;
      prefetchCrmLookupData(ref, me);
      ref.read(notificationsProvider.notifier).load(silent: true);
      unawaited(ref.read(dashboardWeatherProvider.notifier).refresh());
      final uid = ref.read(currentUserIdProvider)?.trim();
      if (uid != null && uid.isNotEmpty) {
        final loadAttendance =
            me == null ||
            me.hasNav(RbacPageKey.attendance) ||
            me.hasNav(RbacPageKey.hr);
        if (loadAttendance) {
          ref.read(attendanceProvider.notifier).loadToday();
        }
      }
      if (me == null) return;
      if (me.hasNav(RbacPageKey.sales)) {
        ref.read(salesProvider.notifier).loadSales();
      }
      if (me.hasNav(RbacPageKey.tasks)) {
        ref.read(tasksProvider.notifier).loadTasks();
      }
      if (me.canNavContacts) {
        ref.read(contactsProvider.notifier).loadContacts();
      }
      return;
    }

    if (id == _kMore) {
      // Refetch every visit; `loadedTabs` must not skip this.
      ref.read(rbacProvider.notifier).load(silent: true);
      return;
    }

    if (id == _kLunch) {
      final loaded = ref.read(loadedTabsProvider);
      if (!loaded.contains(id)) {
        // First visit: bootstrap only (includes today polls). Avoid overlapping
        // loadTodayPolls that share _todayPollsRequestId and discard winners.
        ref.read(loadedTabsProvider.notifier).update((s) => {...s, id});
        unawaited(ref.read(lunchProvider.notifier).bootstrapUser());
      } else {
        // Later visits: silent refresh so remote reopen/close shows up.
        unawaited(ref.read(lunchProvider.notifier).loadTodayPolls(silent: true));
      }
      return;
    }

    final loaded = ref.read(loadedTabsProvider);
    if (loaded.contains(id)) return;

    ref.read(loadedTabsProvider.notifier).update((s) => {...s, id});

    switch (id) {
      case _kAttendance:
        ref.read(attendanceProvider.notifier).loadToday();
        unawaited(ref.read(shiftProvider.notifier).loadShifts());
        break;
      case _kExpenses:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    // Rebuild only when RBAC *permissions* change (digest) or JWT admin changes — not on
    // every [RbacState] update (e.g. `loading`), which was flashing the whole shell.
    ref.watch(rbacAccessDigestProvider);
    ref.watch(authProvider.select((a) => a.user?.isAdmin ?? false));

    final rbacState = ref.read(rbacProvider);
    final tabIds = _tabIds(rbacState);
    final pages = _memoizedTabPages(tabIds);
    final navItems = _shellNavItems(tabIds);

    ref.listen<RbacState>(rbacProvider, (previous, next) {
      final prevIds = _tabIds(previous ?? RbacState.empty);
      final nextIds = _tabIds(next);
      final nextIdSet = nextIds.toSet();
      ref
          .read(loadedTabsProvider.notifier)
          .update((s) => s.intersection(nextIdSet));
      if (prevIds.length != nextIds.length) {
        final cur = ref.read(selectedTabProvider);
        if (cur >= nextIds.length) {
          ref.read(selectedTabProvider.notifier).state = 0;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            _jumpAttachedPages(0);
          });
        }
      }
      if (next.status == RbacLoadStatus.loaded && next.me != null) {
        prefetchCrmLookupData(ref, next.me);
        final prevMe = previous?.me;
        if (prevMe == null || !next.me!.sameUiAccessAs(prevMe)) {
          // Allow module data refetch when only `effective` changes (e.g. contacts user→admin).
          ref.read(loadedTabsProvider.notifier).state = {};
          final idx = ref
              .read(selectedTabProvider)
              .clamp(0, nextIds.length - 1);
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            _loadTabData(nextIds, idx);
          });
        }
      }
    });

    final rawIndex = ref.watch(selectedTabProvider);
    final selectedTab = rawIndex.clamp(0, tabIds.length - 1);
    if (rawIndex != selectedTab) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ref.read(selectedTabProvider.notifier).state = selectedTab;
      });
    }

    _ensurePageController(tabIds, selectedTab);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: LiveMotion(
        child: Stack(
        children: [
          Column(
        children: [
          const OfflineBanner(),
          Expanded(
            child: _TabSpeedFlash(
              controller: _pageController!,
              child: RepaintBoundary(
                child: PageView(
                  key: ValueKey<String>(tabIds.join('|')),
                  controller: _pageController,
                  physics: _tabSwipePhysics,
                  onPageChanged: (index) {
                    _commitTab(tabIds, index);
                  },
                  children: [
                    for (var i = 0; i < pages.length; i++)
                      TickerMode(
                        enabled: i == selectedTab,
                        child: pages[i],
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onHorizontalDragStart: (details) =>
            _onNavBarHorizontalDragStart(details, tabIds.length, selectedTab),
        onHorizontalDragUpdate: (details) {
          _updateNavBarPreviewFromDrag(details, tabIds.length);
        },
        onHorizontalDragEnd: (_) {
          final preview =
              _navBarPreviewIndex?.clamp(0, tabIds.length - 1) ??
              selectedTab.clamp(0, tabIds.length - 1);
          setState(() {
            _navBarDragging = false;
          });
          _jumpPageToNavPreview(preview, tabIds.length);
        },
        onHorizontalDragCancel: () {
          setState(() {
            _navBarDragging = false;
            _navBarPreviewIndex = null;
          });
        },
        child: AnimatedBuilder(
          animation: _pageController!,
          builder: (context, _) {
            final pageIdx = _visiblePage(_pageController)
                    ?.round()
                    .clamp(0, tabIds.length - 1) ??
                selectedTab;
            // While dragging, pill follows [_navBarPreviewIndex]; after release it
            // matches [pageIdx] once [_jumpPageToNavPreview] clears the preview.
            final navIdx = _navBarPreviewIndex != null
                ? _navBarPreviewIndex!.clamp(0, tabIds.length - 1)
                : pageIdx;
            return FloatingPillNav(
              key: _bottomNavBarKey,
              items: [
                for (final item in navItems)
                  FloatingPillNavItem(
                    icon: item.icon,
                    selectedIcon: item.selectedIcon,
                    label: item.label,
                  ),
              ],
              selectedIndex: navIdx,
              dragging: _navBarDragging,
              onDestinationSelected: (index) {
                _switchToTab(index, tabIds, selectedTab);
              },
            );
          },
        ),
      ),
          ),
        ],
        ),
      ),
    );
  }
}

/// Speed streak while the shell [PageView] is between pages.
///
/// Listens after the scroll tick, not by wrapping the page in an
/// [AnimatedBuilder] on the same controller. That wrap attached a second
/// view and made tab changes throw.
class _TabSpeedFlash extends StatefulWidget {
  const _TabSpeedFlash({required this.controller, required this.child});

  final PageController controller;
  final Widget child;

  @override
  State<_TabSpeedFlash> createState() => _TabSpeedFlashState();
}

class _TabSpeedFlashState extends State<_TabSpeedFlash> {
  double _travel = 0;
  bool _queued = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onTick);
  }

  @override
  void didUpdateWidget(covariant _TabSpeedFlash oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onTick);
      widget.controller.addListener(_onTick);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onTick);
    super.dispose();
  }

  void _onTick() {
    final phase = WidgetsBinding.instance.schedulerPhase;
    final duringLayout = phase == SchedulerPhase.persistentCallbacks ||
        phase == SchedulerPhase.midFrameMicrotasks;
    if (duringLayout) {
      if (_queued) return;
      _queued = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _queued = false;
        if (mounted) _apply();
      });
      return;
    }
    _apply();
  }

  void _apply() {
    final page = _pageOf(widget.controller);
    final travel = page == null
        ? 0.0
        : ((page - page.round()).abs() * 2 * 0.8).clamp(0.0, 1.0);
    if ((travel - _travel).abs() < 0.004) return;
    setState(() => _travel = travel);
  }

  static double? _pageOf(PageController controller) {
    if (!controller.hasClients) return null;
    double? page;
    for (final position in controller.positions) {
      if (!position.hasPixels ||
          !position.hasViewportDimension ||
          position.viewportDimension <= 0) {
        continue;
      }
      page = position.pixels / position.viewportDimension;
    }
    return page;
  }

  @override
  Widget build(BuildContext context) {
    return SpeedBlur(travel: _travel, child: widget.child);
  }
}

/// One bottom-nav destination (icons + label).
class _ShellNavItem {
  const _ShellNavItem({
    required this.icon,
    required this.selectedIcon,
    required this.label,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
}

