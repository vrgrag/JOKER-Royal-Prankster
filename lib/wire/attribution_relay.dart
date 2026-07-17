import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:appsflyer_sdk/appsflyer_sdk.dart';
import 'package:flutter/foundation.dart';

import '../setup/court_identity.dart';
import '../setup/vault_strings.dart';
import 'masked_http.dart';

// ============================================================
// ATTRIBUTION RELAY — AppsFlyer install + deep-link intake
// ============================================================
// Collects the install conversion payload, deep-link click event
// and app-open attribution, then folds them into the verdict
// request body assembled by [composeVerdictBody].
//
// Organic false-positive guard: AppsFlyer occasionally reports
// af_status == "Organic" on the first conversion callback for a
// genuinely paid install. When that happens we wait a few seconds
// and re-query the GCD endpoint to obtain the real attribution.
//
// If no dev key is configured, the relay short-circuits: the
// install-data future completes immediately so the shell does not
// stall for 30 s before falling back to the arena.
// ============================================================

class AttributionRelay {
  AppsflyerSdk? _sdk;

  Map<String, dynamic>? _installBundle;
  Map<String, dynamic>? _deepLinkBundle;
  Map<String, dynamic>? _openBundle;

  final Completer<Map<String, dynamic>> _installReady =
      Completer<Map<String, dynamic>>();
  final Completer<void> _deepLinkReady = Completer<void>();

  bool _kindled = false;

  /// Starts the SDK and wires callbacks. Safe to call more than once.
  Future<void> kindle() async {
    if (_kindled) return;
    _kindled = true;

    final String devKey = CourtIdentity.attributionKey;
    if (devKey.isEmpty) {
      _resolveInstall(<String, dynamic>{});
      _resolveDeepLink();
      return;
    }

    final AppsFlyerOptions options = AppsFlyerOptions(
      afDevKey: devKey,
      appId: CourtIdentity.storeNumericId,
      showDebug: kDebugMode,
      timeToWaitForATTUserAuthorization: 10,
    );

    final AppsflyerSdk sdk = AppsflyerSdk(options);
    _sdk = sdk;

    sdk.onInstallConversionData((dynamic res) async {
      final Map<String, dynamic> payload = _unwrap(res);
      final String? status = payload['af_status']?.toString();
      if (status == 'Organic') {
        await Future<void>.delayed(
          Duration(seconds: CourtIdentity.organicRecheckDelay),
        );
        final Map<String, dynamic>? recheck = await _gcdRecheck();
        _installBundle = recheck ?? payload;
      } else {
        _installBundle = payload;
      }
      _resolveInstall(_installBundle ?? <String, dynamic>{});
    });

    sdk.onAppOpenAttribution((dynamic res) {
      _openBundle = _unwrap(res);
    });

    sdk.onDeepLinking((DeepLinkResult result) {
      final Map<String, dynamic>? click = result.deepLink?.clickEvent;
      if (click != null) {
        _deepLinkBundle = Map<String, dynamic>.from(click);
      }
      _resolveDeepLink();
    });

    try {
      await sdk.initSdk(
        registerConversionDataCallback: true,
        registerOnAppOpenAttributionCallback: true,
        registerOnDeepLinkingCallback: true,
      );
    } catch (_) {
      _resolveInstall(<String, dynamic>{});
      _resolveDeepLink();
    }
  }

  /// Waits up to [seconds] for the install conversion payload.
  Future<Map<String, dynamic>> awaitInstallBundle({int seconds = 30}) {
    return _installReady.future.timeout(
      Duration(seconds: seconds),
      onTimeout: () => <String, dynamic>{},
    );
  }

  /// Waits up to 5 s for the deep-link callback.
  Future<void> awaitDeepLink() {
    return _deepLinkReady.future
        .timeout(const Duration(seconds: 5), onTimeout: () {});
  }

  Future<String?> currentUid() async {
    if (_sdk == null) return null;
    try {
      return await _sdk!.getAppsFlyerUID();
    } catch (_) {
      return null;
    }
  }

  /// Merges attribution + device fields into a single flat body suitable
  /// for the verdict endpoint.
  Future<Map<String, dynamic>> composeVerdictBody({
    required String locale,
    String? pushToken,
  }) async {
    final Map<String, dynamic> body = <String, dynamic>{};

    if (_installBundle != null) body.addAll(_installBundle!);
    _deepLinkBundle?.forEach(
        (String k, dynamic v) => body.putIfAbsent(k, () => v));
    _openBundle?.forEach(
        (String k, dynamic v) => body.putIfAbsent(k, () => v));

    body['af_id'] = await currentUid() ?? '';
    body['bundle_id'] = CourtIdentity.packageId;
    body['os'] = Platform.isAndroid ? 'Android' : 'iOS';
    body['store_id'] = CourtIdentity.marketId;
    body['locale'] = locale;

    // Never write empty string or null — omit the key when the FCM token
    // is not yet known so the backend can distinguish "no push subsystem"
    // from "empty token" (see android_gray_guide.md §"Config Request
    // Contract" §3, §5).
    if (pushToken != null && pushToken.isNotEmpty) {
      body['push_token'] = pushToken;
    }
    final String project = CourtIdentity.messagingProject;
    if (project.isNotEmpty) {
      body['firebase_project_id'] = project;
    }

    if (kDebugMode) {
      debugPrint('[AttributionRelay] verdict body: ${jsonEncode(body)}');
    }
    return body;
  }

  Future<Map<String, dynamic>?> _gcdRecheck() async {
    try {
      final String? deviceId = await currentUid();
      if (deviceId == null) return null;
      final String appId = Platform.isIOS
          ? CourtIdentity.storeNumericId
          : CourtIdentity.packageId;
      final String url = unlockGcdUrl(appId, deviceId);
      if (url.isEmpty) return null;

      final dynamic response = await foolHttp.get(
        Uri.parse(url),
        headers: <String, String>{
          'authorization': 'Bearer ${CourtIdentity.attributionKey}',
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
    } catch (_) {}
    return null;
  }

  void _resolveInstall(Map<String, dynamic> data) {
    if (!_installReady.isCompleted) _installReady.complete(data);
  }

  void _resolveDeepLink() {
    if (!_deepLinkReady.isCompleted) _deepLinkReady.complete();
  }

  static Map<String, dynamic> _unwrap(dynamic res) {
    if (res is! Map) return <String, dynamic>{};
    final dynamic inner = res['payload'] ?? res['data'] ?? res;
    if (inner is Map) {
      return inner.map(
        (dynamic k, dynamic v) =>
            MapEntry<String, dynamic>(k.toString(), v),
      );
    }
    return <String, dynamic>{};
  }
}
