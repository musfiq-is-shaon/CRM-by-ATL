import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/services/ios_force_update_service.dart';
import '../../core/theme/app_theme_colors.dart';
import '../../core/theme/design_tokens.dart';

/// iOS equivalent of Android Play Core IMMEDIATE update in `MainActivity`.
///
/// Apple has no in-app install API, so this replaces the app with a
/// non-dismissible screen and keeps re-checking on resume until the store
/// version is no longer newer. Lookup failures retry with backoff and do not
/// lock the user out.
class IosForceUpdateGate extends StatefulWidget {
  const IosForceUpdateGate({
    super.key,
    required this.child,
    this.service,
  });

  final Widget child;
  final IosForceUpdateService? service;

  @override
  State<IosForceUpdateGate> createState() => _IosForceUpdateGateState();
}

class _IosForceUpdateGateState extends State<IosForceUpdateGate>
    with WidgetsBindingObserver {
  late final IosForceUpdateService _service =
      widget.service ?? IosForceUpdateService();
  IosUpdateInfo? _required;
  bool _checking = false;
  int _retryAttempt = 0;
  Timer? _retryTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  @override
  void dispose() {
    _retryTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_check());
    }
  }

  Future<void> _check() async {
    if (_checking || !mounted) return;
    _checking = true;
    try {
      final result = await _service.check();
      if (!mounted) return;
      switch (result.status) {
        case IosUpdateCheckStatus.skipped:
        case IosUpdateCheckStatus.upToDate:
          _retryAttempt = 0;
          if (_required != null) {
            setState(() => _required = null);
          }
        case IosUpdateCheckStatus.required:
          _retryAttempt = 0;
          final info = result.info;
          if (info != null && _required?.storeVersion != info.storeVersion) {
            setState(() => _required = info);
          } else if (info != null && _required == null) {
            setState(() => _required = info);
          }
        case IosUpdateCheckStatus.failed:
          _scheduleRetry();
      }
    } finally {
      _checking = false;
    }
  }

  /// Same capped exponential backoff as Android `MainActivity.scheduleRetry`.
  void _scheduleRetry() {
    _retryTimer?.cancel();
    _retryAttempt++;
    final delayMs = (1000 * (1 << (_retryAttempt - 1).clamp(0, 10)))
        .clamp(1000, 10000);
    _retryTimer = Timer(Duration(milliseconds: delayMs), () {
      unawaited(_check());
    });
  }

  Future<void> _openStore() async {
    final info = _required;
    if (info == null) return;
    final opened = await launchUrl(
      info.storeUrl,
      mode: LaunchMode.externalApplication,
    );
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not open the App Store. Try again.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final required = _required;
    if (required == null) return widget.child;
    return _IosForceUpdateScreen(
      info: required,
      onUpdate: _openStore,
    );
  }
}

class _IosForceUpdateScreen extends StatelessWidget {
  const _IosForceUpdateScreen({
    required this.info,
    required this.onUpdate,
  });

  final IosUpdateInfo info;
  final Future<void> Function() onUpdate;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bg = AppThemeColors.backgroundColor(context);
    final textPrimary = AppThemeColors.textPrimaryColor(context);
    final textSecondary = AppThemeColors.textSecondaryColor(context);

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: bg,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.system_update_alt_rounded,
                  size: 56,
                  color: cs.primary,
                ),
                const SizedBox(height: AppSpacing.lg),
                Text(
                  'Update required',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        color: textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'A newer version (${info.storeVersion}) is available. '
                  'Update CRM to continue. You are on ${info.currentVersion}.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: textSecondary,
                      ),
                ),
                const SizedBox(height: AppSpacing.xl),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: onUpdate,
                    child: const Text('Update Now'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
