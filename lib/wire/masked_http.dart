import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:http/http.dart' as http;

import '../setup/vault_strings.dart';

// ============================================================
// MASKED HTTP — outbound client dressed as a real device Chrome
// ============================================================
// The verdict POST, GCD attribution refresh and push image fetch
// all share one user-agent string that mimics the real device's
// Chrome / Safari. Dart's default UA is an obvious fingerprint.
//
// Chrome / WebKit version fragments are decoded from
// lib/setup/vault_strings.dart so they never appear as plaintext.
// ============================================================

class MaskedHttpClient extends http.BaseClient {
  final http.Client _inner = http.Client();
  String _ua = 'Mozilla/5.0';

  String get userAgent => _ua;

  /// Reads device info once and assembles the UA. Call from main().
  Future<void> warmUp() async {
    final String chrome = _fallback(unlockChromeVersion(), '149.0.0.0');
    final String webkit = _fallback(unlockWebkitVersion(), '537.36');

    try {
      final DeviceInfoPlugin probe = DeviceInfoPlugin();
      if (Platform.isAndroid) {
        final AndroidDeviceInfo a = await probe.androidInfo;
        final String buildTag = a.display.isNotEmpty ? a.display : a.id;
        _ua = 'Mozilla/5.0 (Linux; Android ${a.version.release}; '
            '${a.brand} ${a.model} Build/$buildTag) '
            'AppleWebKit/$webkit (KHTML, like Gecko) '
            'Chrome/$chrome Mobile Safari/$webkit';
      } else if (Platform.isIOS) {
        final IosDeviceInfo i = await probe.iosInfo;
        final String v = i.systemVersion.replaceAll('.', '_');
        _ua = 'Mozilla/5.0 (iPhone; CPU iPhone OS $v like Mac OS X) '
            'AppleWebKit/$webkit (KHTML, like Gecko) '
            'Version/${i.systemVersion} Mobile/15E148 Safari/$webkit';
      }
    } catch (_) {
      _ua = 'Mozilla/5.0 (Linux; Android 14; Pixel 8 Build/UP1A.230905) '
          'AppleWebKit/$webkit (KHTML, like Gecko) '
          'Chrome/$chrome Mobile Safari/$webkit';
    }
  }

  static String _fallback(String value, String other) =>
      value.isNotEmpty ? value : other;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers.putIfAbsent('User-Agent', () => _ua);
    return _inner.send(request);
  }

  @override
  void close() => _inner.close();
}

/// Process-wide client. Every wire component reuses this one instance so
/// the UA is set exactly once.
final MaskedHttpClient foolHttp = MaskedHttpClient();
