import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../network/storage_service.dart';

/// Xiaomi/MIUI (and similar OEMs) drop FCM after Recents swipe unless battery
/// is unrestricted. Payload cannot override that.
class OemPushDelivery {
  OemPushDelivery._();

  static const _channel = MethodChannel('app.atl.crm/oem_push');

  static Future<void> ensureOnce() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      final aggressive = await _channel.invokeMethod<bool>('isAggressiveOem') ?? false;
      if (!aggressive) return;

      final ignoring =
          await _channel.invokeMethod<bool>('isIgnoringBatteryOptimizations') ?? false;
      if (!ignoring) {
        await _channel.invokeMethod<bool>('requestIgnoreBatteryOptimizations');
      }

      final storage = StorageService();
      if (await storage.getOemPushSetupDone()) return;
      await storage.setOemPushSetupDone();
      await _channel.invokeMethod<bool>('openBackgroundSettings');
    } catch (e) {
      if (kDebugMode) {
        debugPrint('OEM push setup: $e');
      }
    }
  }
}
