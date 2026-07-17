import 'package:clarity_flutter/clarity_flutter.dart';

import '../setup/beacon_env.dart';

// ============================================================
// BEACON — crash-safe facade over Microsoft Clarity
// ============================================================
// Clarity records the NATIVE Flutter surface (loading, invite,
// game, and the WebView container). The DOM inside the WebView
// is invisible to replay — the offer-site funnel (register,
// login, deposit) is only visible if we emit custom events from
// the JS probe wired in [PortalCurtain].
//
// Every call is guarded so a Clarity failure can NEVER bubble
// into the gray flow and break routing. Do not call Clarity
// directly — always route through this facade.
// ============================================================

class Beacon {
  const Beacon._();

  static ClarityConfig get config => ClarityConfig(
        projectId: kBeaconProjectId,
        logLevel: LogLevel.None,
      );

  /// Groups the session by AppsFlyer id + attaches attribution tags.
  /// No-op on an empty id so a missing af_id never wipes a good id.
  static void identify(String? aid, {Map<String, String> tags = const {}}) {
    if (aid != null && aid.isNotEmpty) {
      _guard(() => Clarity.setCustomUserId(_clip(aid, 255)));
      tag('aid', aid);
    }
    tags.forEach(tag);
  }

  /// Sets the current screen label AND fires a stable per-screen event.
  static void enter(String screen) {
    label(screen);
    fire('screen_$screen');
  }

  /// Sets the current screen label + mirrors into the persistent
  /// `last_screen` tag (Clarity keeps the LAST tag value per session,
  /// so filtering by last_screen instantly shows the drop-off screen).
  static void label(String screen) => _guard(() {
        Clarity.setCurrentScreenName(_clip(screen, 255));
        Clarity.setCustomTag('last_screen', _clip(screen, 255));
      });

  static void fire(String name) =>
      _guard(() => Clarity.sendCustomEvent(_clip(name, 254)));

  static void tag(String key, String value) {
    if (value.isEmpty) return;
    _guard(() => Clarity.setCustomTag(key, _clip(value, 255)));
  }

  static String _clip(String v, int max) =>
      v.length <= max ? v : v.substring(0, max);

  static void _guard(void Function() body) {
    try {
      body();
    } catch (_) {}
  }
}
