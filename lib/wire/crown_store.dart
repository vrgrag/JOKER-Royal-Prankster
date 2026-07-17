import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/royal_route.dart';

// ============================================================
// CROWN STORE — persistence for Royal Prankster's shell
// ============================================================
// Plain flags live in SharedPreferences; URLs (cached content link,
// pending push link) live in encrypted secure storage. Keys are
// deliberately terse so a prefs dump does not reveal intent.
// ============================================================

class CrownStore {
  CrownStore({FlutterSecureStorage? secure})
      : _sealed = secure ?? const FlutterSecureStorage();

  static const String _kRoute = 'royal_route_v1';
  static const String _kPortalLink = 'pt_blob';
  static const String _kPortalTtl = 'pt_ttl';
  static const String _kInviteWakeAt = 'invite_wake_at';
  static const String _kAlertOk = 'alert_ok';
  static const String _kAlertBlockedByOs = 'alert_blocked_os';
  static const String _kPendingPush = 'push_pending';

  late final SharedPreferences _plain;
  final FlutterSecureStorage _sealed;

  Future<void> warmUp() async {
    _plain = await SharedPreferences.getInstance();
  }

  // ── Locked-in route ──
  RoyalRoute readRoute() => RoyalRoute.decode(_plain.getString(_kRoute));

  Future<void> writeRoute(RoyalRoute route) =>
      _plain.setString(_kRoute, route.encode());

  // ── Cached content link (sealed) ──
  Future<String?> readPortal() => _sealed.read(key: _kPortalLink);

  Future<void> writePortal(String link) =>
      _sealed.write(key: _kPortalLink, value: link);

  // ── Content link expiry ──
  int? readPortalTtl() => _plain.getInt(_kPortalTtl);

  Future<void> writePortalTtl(int unixSeconds) =>
      _plain.setInt(_kPortalTtl, unixSeconds);

  bool isPortalStale() {
    final int? ttl = readPortalTtl();
    if (ttl == null) return true;
    return _nowSeconds() >= ttl;
  }

  // ── Notification permission state ──
  bool isAlertAllowed() => _plain.getBool(_kAlertOk) ?? false;

  Future<void> writeAlertAllowed(bool value) =>
      _plain.setBool(_kAlertOk, value);

  bool isAlertBlockedByOs() =>
      _plain.getBool(_kAlertBlockedByOs) ?? false;

  Future<void> markAlertBlockedByOs() =>
      _plain.setBool(_kAlertBlockedByOs, true);

  int? readInviteWake() => _plain.getInt(_kInviteWakeAt);

  Future<void> writeInviteWake(int unixSeconds) =>
      _plain.setInt(_kInviteWakeAt, unixSeconds);

  /// Whether to show the push-invite promo before the WebView.
  bool shouldPromptAlerts() {
    if (isAlertAllowed()) return false;
    if (isAlertBlockedByOs()) return false;
    final int? until = readInviteWake();
    if (until == null) return true;
    return _nowSeconds() >= until;
  }

  // ── One-shot push link (sealed) ──
  Future<void> stashPendingPush(String? link) async {
    if (link == null) {
      await _sealed.delete(key: _kPendingPush);
    } else {
      await _sealed.write(key: _kPendingPush, value: link);
    }
  }

  Future<String?> takePendingPush() async {
    final String? link = await _sealed.read(key: _kPendingPush);
    if (link != null) await _sealed.delete(key: _kPendingPush);
    return link;
  }

  static int _nowSeconds() =>
      DateTime.now().millisecondsSinceEpoch ~/ 1000;
}
