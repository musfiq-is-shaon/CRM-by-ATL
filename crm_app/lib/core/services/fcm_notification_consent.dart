import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Same key as [StorageService] notification settings — usable from FCM background isolate.
Future<bool> userOptedInToAppNotifications() async {
  try {
    const storage = FlutterSecureStorage(
      aOptions: AndroidOptions(encryptedSharedPreferences: true),
      iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock),
    );
    final raw = await storage.read(key: 'notification_settings');
    if (raw == null || raw.isEmpty) return false;
    final decoded = jsonDecode(raw);
    if (decoded is Map && decoded['enabled'] == true) return true;
  } catch (_) {}
  return false;
}
