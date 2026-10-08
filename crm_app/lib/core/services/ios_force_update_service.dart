import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';

class IosUpdateInfo {
  const IosUpdateInfo({
    required this.currentVersion,
    required this.storeVersion,
    required this.storeUrl,
  });

  final String currentVersion;
  final String storeVersion;
  final Uri storeUrl;
}

enum IosUpdateCheckStatus {
  /// Not iOS (or web) — skip the gate.
  skipped,

  /// Store listing is not newer than the installed build.
  upToDate,

  /// A newer App Store version is available.
  required,

  /// Lookup failed; caller should retry. Do not lock the user out.
  failed,
}

class IosUpdateCheckResult {
  const IosUpdateCheckResult._(this.status, [this.info]);

  const IosUpdateCheckResult.skipped() : this._(IosUpdateCheckStatus.skipped);

  const IosUpdateCheckResult.upToDate() : this._(IosUpdateCheckStatus.upToDate);

  const IosUpdateCheckResult.failed() : this._(IosUpdateCheckStatus.failed);

  IosUpdateCheckResult.required(IosUpdateInfo info)
      : this._(IosUpdateCheckStatus.required, info);

  final IosUpdateCheckStatus status;
  final IosUpdateInfo? info;
}

/// Checks the public App Store listing for a newer iOS version.
///
/// Unlike Google Play, Apple has no native immediate-update API. The supported
/// equivalent of [MainActivity]'s Play Core IMMEDIATE flow is to block the UI
/// and send the user to the App Store until they install the new build.
class IosForceUpdateService {
  IosForceUpdateService({http.Client? client})
      : _client = client ?? http.Client();

  final http.Client _client;

  Future<IosUpdateCheckResult> check() async {
    if (kIsWeb || !Platform.isIOS) {
      return const IosUpdateCheckResult.skipped();
    }

    try {
      final package = await PackageInfo.fromPlatform();
      final listing = await _lookupListing(package.packageName);
      if (listing == null) {
        return const IosUpdateCheckResult.failed();
      }

      final storeVersion = listing['version']?.toString().trim() ?? '';
      final trackId = listing['trackId']?.toString().trim() ?? '';
      final webUrl = listing['trackViewUrl']?.toString().trim() ?? '';
      if (storeVersion.isEmpty) {
        return const IosUpdateCheckResult.failed();
      }
      if (!isStoreVersionNewer(storeVersion, package.version)) {
        return const IosUpdateCheckResult.upToDate();
      }

      final storeUrl = _storeUrl(trackId: trackId, webUrl: webUrl);
      if (storeUrl == null) {
        return const IosUpdateCheckResult.failed();
      }

      return IosUpdateCheckResult.required(
        IosUpdateInfo(
          currentVersion: package.version,
          storeVersion: storeVersion,
          storeUrl: storeUrl,
        ),
      );
    } catch (error, stackTrace) {
      debugPrint('App Store update check failed: $error\n$stackTrace');
      return const IosUpdateCheckResult.failed();
    }
  }

  /// Tries a country-scoped lookup first, then the global listing.
  Future<Map<String, dynamic>?> _lookupListing(String bundleId) async {
    final country = PlatformDispatcher.instance.locale.countryCode
        ?.trim()
        .toLowerCase();
    if (country != null && country.isNotEmpty) {
      final regional = await _lookup(bundleId, country: country);
      if (regional != null) return regional;
    }
    return _lookup(bundleId);
  }

  Future<Map<String, dynamic>?> _lookup(
    String bundleId, {
    String? country,
  }) async {
    final query = <String, String>{'bundleId': bundleId};
    if (country != null) query['country'] = country;

    final response = await _client
        .get(Uri.https('itunes.apple.com', '/lookup', query))
        .timeout(const Duration(seconds: 10));
    if (response.statusCode != 200) return null;

    final decoded = jsonDecode(response.body);
    if (decoded is! Map || decoded['results'] is! List) return null;
    final results = decoded['results'] as List;
    if (results.isEmpty || results.first is! Map) return null;
    return Map<String, dynamic>.from(results.first as Map);
  }

  static Uri? _storeUrl({required String trackId, required String webUrl}) {
    if (trackId.isNotEmpty) {
      return Uri.parse('https://apps.apple.com/app/id$trackId');
    }
    return Uri.tryParse(webUrl);
  }

  @visibleForTesting
  static bool isStoreVersionNewer(String candidate, String current) {
    final candidateParts = _numericParts(candidate);
    final currentParts = _numericParts(current);
    final length = candidateParts.length > currentParts.length
        ? candidateParts.length
        : currentParts.length;
    for (var i = 0; i < length; i++) {
      final a = i < candidateParts.length ? candidateParts[i] : 0;
      final b = i < currentParts.length ? currentParts[i] : 0;
      if (a != b) return a > b;
    }
    return false;
  }

  static List<int> _numericParts(String version) {
    return version
        .split(RegExp(r'[.+-]'))
        .map((part) => int.tryParse(RegExp(r'\d+').stringMatch(part) ?? '') ?? 0)
        .toList();
  }
}
