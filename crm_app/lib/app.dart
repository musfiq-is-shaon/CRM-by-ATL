import 'dart:async' show Timer, unawaited;

import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/services/attendance_reminder_controller.dart';
import 'core/services/fcm_notification_sync.dart';
import 'core/services/fcm_service.dart';
import 'core/services/in_app_notification_poll.dart';
import 'core/services/oem_push_delivery.dart';
import 'core/navigation/app_navigator.dart';
import 'core/services/notification_service.dart';
import 'data/repositories/notification_repository.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/design_tokens.dart';
import 'core/theme/theme_extensions.dart';
import 'presentation/providers/accent_color_provider.dart';
import 'presentation/providers/amoled_provider.dart';
import 'presentation/providers/attendance_provider.dart';
import 'presentation/providers/auth_provider.dart';
import 'presentation/providers/dashboard_weather_provider.dart';
import 'presentation/providers/lunch_provider.dart';
import 'presentation/providers/notifications_provider.dart';
import 'presentation/providers/user_profile_shift_provider.dart';
import 'core/network/session_expiration_provider.dart';
import 'presentation/providers/rbac_provider.dart';
import 'presentation/providers/theme_provider.dart';
import 'data/repositories/company_repository.dart';
import 'data/repositories/user_repository.dart';
import 'presentation/pages/auth/login_page.dart';
import 'presentation/pages/main/shell_page.dart' show ShellPage, loadedTabsProvider, selectedTabProvider;
import 'presentation/widgets/app_launch_loader.dart';
import 'presentation/widgets/ios_force_update_gate.dart';
import 'presentation/providers/sale_provider.dart';
import 'presentation/providers/task_provider.dart';
import 'presentation/providers/contact_provider.dart';
import 'presentation/providers/leave_provider.dart';

class CRMApp extends ConsumerStatefulWidget {
  const CRMApp({super.key});

  @override
  ConsumerState<CRMApp> createState() => _CRMAppState();
}

class _CRMAppState extends ConsumerState<CRMApp>
    with WidgetsBindingObserver, TickerProviderStateMixin {
  static const _minLaunchDuration = Duration(milliseconds: 300);

  bool _fcmBridgeRegistered = false;
  bool _launchHold = true;
  bool _introFinished = false;
  bool _splashFading = false;
  bool _splashDismissed = false;
  bool _splashFadeStarted = false;
  late final AnimationController _splashFade;
  late final AnimationController _enter;
  late final CurvedAnimation _enterCurved;
  late final Animation<Offset> _enterSlide;
  late final Animation<double> _enterScale;
  Timer? _inAppNotificationPollTimer;

  @override
  void initState() {
    super.initState();
    _splashFade = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 640),
      value: 1,
    );
    _enter = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 640),
    );
    _enterCurved = CurvedAnimation(parent: _enter, curve: Curves.easeOutCubic);
    _enterSlide = Tween<Offset>(
      begin: const Offset(0, 0.06),
      end: Offset.zero,
    ).animate(_enterCurved);
    _enterScale = Tween<double>(begin: 0.94, end: 1).animate(_enterCurved);
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await Future.wait([
        _runStartup(),
        Future<void>.delayed(_minLaunchDuration),
      ]);
      if (!mounted) return;
      setState(() => _launchHold = false);
      _tryFadeOutSplash();
    });
  }

  Future<void> _runStartup() async {
    await ref.read(themeProvider.notifier).init();
    await ref.read(accentColorProvider.notifier).init();
    await ref.read(amoledDarkProvider.notifier).init();
    if (!mounted) return;
    await ref.read(authProvider.notifier).checkAuthStatus();
    if (!mounted) return;
    if (ref.read(authProvider).status == AuthStatus.authenticated) {
      _ensureFcmAndNotificationPolling();
    }
  }

  @override
  void dispose() {
    _inAppNotificationPollTimer?.cancel();
    _splashFade.dispose();
    _enter.dispose();
    _enterCurved.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _ensureFcmAndNotificationPolling() {
    if (!mounted) return;
    if (ref.read(authProvider).status != AuthStatus.authenticated) return;
    if (!_fcmBridgeRegistered) {
      _fcmBridgeRegistered = true;
      final repo = ref.read(notificationRepositoryProvider);
      FcmService.instance.bindBackend(
        registerToken: (token, platform) => repo.registerDevice(
          deviceToken: token,
          platform: platform,
        ),
        removeToken: repo.removeDevice,
      );
      FcmService.instance.setForegroundSideEffects((
        message, {
        required showedTray,
        required fromTap,
      }) async {
        await syncNotificationsAndMaybeShowTrayFromApi(
          ref,
          message,
          alreadyShowedTrayFromFcmPayload: showedTray,
          fromTap: fromTap,
        );
      });
      unawaited(() async {
        await Future<void>.delayed(const Duration(milliseconds: 400));
        await FcmService.instance.refreshFcmRegistrationIfPossible();
        await FcmService.instance.handleInitialMessageOpenedApp();
        await OemPushDelivery.ensureOnce();
      }());
    }
    _inAppNotificationPollTimer?.cancel();
    _inAppNotificationPollTimer = Timer.periodic(
      const Duration(seconds: 25),
      (_) {
        if (!mounted) return;
        if (ref.read(authProvider).status != AuthStatus.authenticated) return;
        unawaited(pollForNewInAppNotifications(ref));
      },
    );
    unawaited(pollForNewInAppNotifications(ref));
  }

  void _stopInAppNotificationPolling() {
    _inAppNotificationPollTimer?.cancel();
    _inAppNotificationPollTimer = null;
  }

  /// Fades the opening screen off only after the wordmark and auth are ready,
  /// with the next screen already painted underneath.
  void _tryFadeOutSplash() {
    if (!mounted || _splashDismissed || _splashFading || _splashFadeStarted) {
      return;
    }
    if (!_introFinished || _launchHold) return;
    final status = ref.read(authProvider).status;
    if (status == AuthStatus.initial || status == AuthStatus.loading) return;
    _splashFadeStarted = true;
    setState(() => _splashFading = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _splashDismissed) return;
      _splashFade.reverse();
      _enter.forward().whenComplete(() {
        if (!mounted) return;
        setState(() => _splashDismissed = true);
      });
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(scheduleAttendanceReminders(ref.read));
      if (ref.read(authProvider).status == AuthStatus.authenticated) {
        unawaited(ref.read(notificationsProvider.notifier).load(silent: true));
        _ensureFcmAndNotificationPolling();
      }
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _stopInAppNotificationPolling();
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(sessionExpirationTickProvider, (previous, next) {
      if (previous != next) {
        ref.read(authProvider.notifier).onSessionExpired();
      }
    });

    ref.listen<AuthState>(authProvider, (previous, next) {
      if (next.status == AuthStatus.authenticated) {
        ref.read(rbacProvider.notifier).load();
        WidgetsBinding.instance.addPostFrameCallback((_) {
          // Defer + short debounce so Shell/RBAC/dashboard network work is not competing
          // with local notification scheduling on the same frame as navigation.
          queueScheduleAttendanceReminders(
            ref.read,
            debounce: const Duration(milliseconds: 200),
          );
          _ensureFcmAndNotificationPolling();
        });
      } else if (next.status == AuthStatus.unauthenticated) {
        ref.read(attendanceProvider.notifier).resetForLogout();
        ref.read(lunchProvider.notifier).clear();
        ref.read(rbacProvider.notifier).clear();
        ref.read(selectedTabProvider.notifier).state = 0;
        ref.read(loadedTabsProvider.notifier).state = {};
        ref.read(companyRepositoryProvider).clearCache();
        ref.read(userRepositoryProvider).clearCache();
        // Drop prior-user scoped UI state (in-flight responses ignored via gens/clear).
        ref.invalidate(notificationsProvider);
        ref.invalidate(dashboardWeatherProvider);
        ref.invalidate(salesProvider);
        ref.invalidate(tasksProvider);
        ref.invalidate(contactsProvider);
        ref.invalidate(leaveProvider);
        ref.invalidate(userProfileShiftProvider);
        unawaited(
          Future(() => NotificationService().cancelAttendanceCheckInReminders()),
        );
        unawaited(FcmService.instance.unregisterFromBackend());
        _fcmBridgeRegistered = false;
        FcmService.instance.setForegroundSideEffects(null);
        _stopInAppNotificationPolling();
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _tryFadeOutSplash();
      });
    });

    // Narrow triggers + debounced reschedule — full [AttendanceState] updates were
    // firing on loading/records and rescheduling local notifications too often.
    ref.listen<String>(
      attendanceProvider.select((s) {
        final t = s.todayAttendance;
        if (t == null) return 'null';
        return '${t.date}|${t.checkInTime?.millisecondsSinceEpoch}|'
            '${t.hasNoShift}|${t.safeStatus}|${t.shiftStartTime}|'
            '${t.shiftEndTime}|${t.assignedShiftId}|${t.shiftName}';
      }),
      (previous, next) {
        queueScheduleAttendanceReminders(ref.read);
      },
    );
    ref.listen<String>(
      userProfileShiftProvider.select((async) {
        final w = async.valueOrNull;
        if (w == null) {
          return 'loading:${async.isLoading}|${async.hasError}';
        }
        return '${w.startTime}|${w.endTime}|${w.weekendDays}';
      }),
      (previous, next) {
        if (previous == next) return;
        queueScheduleAttendanceReminders(ref.read);
      },
    );

    final authState = ref.watch(authProvider);
    final themeMode = ref.watch(themeProvider);
    final accent = ref.watch(accentColorProvider);
    final amoledBlack = ref.watch(amoledDarkProvider);

    return DynamicColorBuilder(
      builder: (ColorScheme? lightDynamic, ColorScheme? darkDynamic) {
        return MaterialApp(
          navigatorKey: appNavigatorKey,
          title: 'CRM',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(accent, lightDynamic),
          darkTheme: AppTheme.dark(
            accent,
            darkDynamic,
            amoledBlack: amoledBlack,
          ),
          themeMode: themeMode,
          themeAnimationStyle: AnimationStyle(
            duration: AppMotion.normal,
            curve: AppMotion.standard,
          ),
          builder: (context, child) {
            final dark = switch (themeMode) {
              ThemeMode.dark => true,
              ThemeMode.light => false,
              ThemeMode.system =>
                MediaQuery.platformBrightnessOf(context) == Brightness.dark,
            };
            return ResolvedTheme(
              dark: dark,
              child: child ?? const SizedBox.shrink(),
            );
          },
          home: IosForceUpdateGate(
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (_splashFading || _splashDismissed)
                  Positioned.fill(
                    key: const ValueKey<String>('destination'),
                    child: FadeTransition(
                      opacity: _enterCurved,
                      child: SlideTransition(
                        position: _enterSlide,
                        child: ScaleTransition(
                          scale: _enterScale,
                          child: authState.status == AuthStatus.authenticated
                              ? const ShellPage()
                              : const LoginPage(),
                        ),
                      ),
                    ),
                  ),
                if (!_splashDismissed)
                  Positioned.fill(
                    key: const ValueKey<String>('splash'),
                    child: FadeTransition(
                      opacity: _splashFade,
                      child: IgnorePointer(
                        ignoring: _splashFading,
                        child: CinematicLaunch(
                          onFinished: () {
                            if (!mounted || _introFinished) return;
                            setState(() => _introFinished = true);
                            _tryFadeOutSplash();
                          },
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
