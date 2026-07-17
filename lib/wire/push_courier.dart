import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'crown_store.dart';
import 'masked_http.dart';

// ============================================================
// PUSH COURIER — Firebase Messaging + local notification display
// ============================================================
// Cold-start taps (app was killed) stash the link so the shell
// opens it on the next launch. Warm taps (background /
// foreground) deliver the link live via [onLive] without
// persisting — push links are strictly one-shot per TZ.
//
// The Android notification channel id MUST match the manifest
// meta-data `default_notification_channel_id`. The small icon is
// a dedicated flame drawable, NEVER the launcher icon (see
// gray_part_pitfalls.md §15).
// ============================================================

/// [FINGERPRINT] Notification channel id — unique per project.
/// Kept in sync with the AndroidManifest meta-data.
const String kAlertChannelId = 'prankster_alerts';

/// Human-readable channel name shown in Android system settings.
const String kAlertChannelName = 'Prankster Alerts';

/// Reference to the small-status flame drawable defined in
/// `res/drawable/ic_stat_flame.xml`.
const String _smallFlameIcon = '@drawable/ic_stat_flame';

@pragma('vm:entry-point')
Future<void> _dormantHandler(RemoteMessage message) async {
  // The OS renders background notifications; the tap is processed
  // on resume (warm) or boot (cold). Nothing to do in this isolate.
}

class PushCourier {
  PushCourier(this._store);

  final CrownStore _store;
  final FlutterLocalNotificationsPlugin _local =
      FlutterLocalNotificationsPlugin();
  FirebaseMessaging? _fm;
  String? _token;
  bool _lit = false;

  /// Live (warm) push link → route straight into the WebView.
  void Function(String link)? onLive;

  /// Fires when FCM rotates the token → re-POST to the verdict endpoint.
  void Function(String token)? onTokenChanged;

  String? get token => _token;

  Future<void> kindle() async {
    if (_lit) return;
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }
      _fm = FirebaseMessaging.instance;
      FirebaseMessaging.onBackgroundMessage(_dormantHandler);

      await _prepareLocal();

      _token = await _fm!.getToken();
      _fm!.onTokenRefresh.listen((String t) {
        _token = t;
        onTokenChanged?.call(t);
      });

      FirebaseMessaging.onMessage.listen(_onForegroundArrival);
      FirebaseMessaging.onMessageOpenedApp.listen(_onWarmTap);

      final RemoteMessage? initial = await _fm!.getInitialMessage();
      if (initial != null) _onColdTap(initial);

      _lit = true;
    } catch (_) {
      // Firebase not yet configured — push stays dormant, app continues.
    }
  }

  Future<void> _prepareLocal() async {
    const AndroidInitializationSettings android =
        AndroidInitializationSettings(_smallFlameIcon);
    const DarwinInitializationSettings ios = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    await _local.initialize(
      const InitializationSettings(android: android, iOS: ios),
      onDidReceiveNotificationResponse: (NotificationResponse r) {
        final String? payload = r.payload;
        if (payload == null || payload.isEmpty) return;
        try {
          final Map<String, dynamic> data =
              jsonDecode(payload) as Map<String, dynamic>;
          final String? link = data['url'] as String?;
          if (link != null && link.isNotEmpty) onLive?.call(link);
        } catch (_) {}
      },
    );

    if (Platform.isAndroid) {
      final AndroidFlutterLocalNotificationsPlugin? plugin =
          _local.resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      await plugin?.createNotificationChannel(
        const AndroidNotificationChannel(
          kAlertChannelId,
          kAlertChannelName,
          description: 'Prankster deals and announcements',
          importance: Importance.high,
        ),
      );
    }
  }

  /// Requests the OS notification permission (Android 13+ dialog).
  /// Records an OS-denied flag so the invite screen never loops back —
  /// see android_gray_guide.md §"ВАЖНО: флаг OS-denied".
  Future<bool> askPermission() async {
    if (_fm == null) return false;
    final NotificationSettings settings = await _fm!.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    final AuthorizationStatus status = settings.authorizationStatus;
    final bool granted = status == AuthorizationStatus.authorized ||
        status == AuthorizationStatus.provisional;

    await _store.writeAlertAllowed(granted);
    if (status == AuthorizationStatus.denied) {
      await _store.markAlertBlockedByOs();
    }
    return granted;
  }

  void _onForegroundArrival(RemoteMessage message) async {
    final RemoteNotification? n = message.notification;
    if (n == null || !Platform.isAndroid) return;

    AndroidNotificationDetails? details;
    final String? imageUrl = n.android?.imageUrl;
    if (imageUrl != null && imageUrl.isNotEmpty) {
      final Uint8List? bytes = await _fetchImage(imageUrl);
      if (bytes != null) {
        details = AndroidNotificationDetails(
          kAlertChannelId,
          kAlertChannelName,
          importance: Importance.high,
          priority: Priority.high,
          icon: _smallFlameIcon,
          styleInformation: BigPictureStyleInformation(
            ByteArrayAndroidBitmap(bytes),
            largeIcon:
                const DrawableResourceAndroidBitmap('@mipmap/ic_launcher'),
          ),
        );
      }
    }

    details ??= const AndroidNotificationDetails(
      kAlertChannelId,
      kAlertChannelName,
      importance: Importance.high,
      priority: Priority.high,
      icon: _smallFlameIcon,
    );

    await _local.show(
      n.hashCode,
      n.title,
      n.body,
      NotificationDetails(android: details),
      payload: message.data.isNotEmpty ? jsonEncode(message.data) : null,
    );
  }

  void _onColdTap(RemoteMessage message) {
    final String? link = message.data['url'] as String?;
    if (link != null && link.isNotEmpty) {
      _store.stashPendingPush(link);
    }
  }

  void _onWarmTap(RemoteMessage message) {
    final String? link = message.data['url'] as String?;
    if (link != null && link.isNotEmpty) {
      onLive?.call(link);
    }
  }

  Future<Uint8List?> _fetchImage(String url) async {
    try {
      final dynamic res = await foolHttp
          .get(Uri.parse(url))
          .timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) return res.bodyBytes as Uint8List;
    } catch (_) {}
    return null;
  }
}
