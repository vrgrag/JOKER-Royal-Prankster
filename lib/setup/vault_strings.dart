import '../cipher/cloak_codec.dart';

// ============================================================
// VAULT STRINGS — encoded endpoints & credentials
// ============================================================
// Every value below is a keystream-encoded byte list produced by
// `dart run tool/hide_secrets.dart`. Plaintext MUST NEVER appear
// as a string literal in this file — that would defeat the whole
// point of the codec.
//
// If the seed OR span in lib/cipher/cloak_codec.dart is changed,
// re-run the packer and paste fresh arrays here — stale arrays
// simply won't decode.
// ============================================================

/// POST endpoint that decides web (gray) vs native (game) mode.
const List<int> _verdictEndpoint = <int>[
  15, 88, 95, 123, 56, 219, 215, 213, 253, 43, 28, 81, 201, 224, 122, 75, 80,
  77, 22, 50, 207, 101, 222, 102, 78, 115, 72, 12, 163, 57, 15, 96, 25, 104,
  127, 98, 92,
];

/// GCD base URL used for the organic-retry attribution refresh.
const List<int> _gcdBase = <int>[
  15, 88, 95, 123, 56, 219, 215, 213, 232, 39, 1, 67, 193, 251, 38, 75, 78,
  86, 22, 32, 198, 110, 149, 119, 15, 125, 8, 2, 227, 62, 7, 122, 10, 39, 99,
  102, 115, 14, 163, 173, 180, 129, 17, 112, 57, 180, 156,
];

/// Chrome version fragment for the forged user-agent (unique per project).
const List<int> _chromeVersion = <int>[
  86, 24, 18, 37, 123, 207, 207, 205, 190, 118, 75, 1, 157, 161,
];

/// WebKit version fragment for the forged user-agent.
const List<int> _webkitVersion = <int>[
  82, 31, 28, 37, 120, 215,
];

/// AppsFlyer Dev Key.
const List<int> _appsflyerKey = <int>[
  62, 77, 96, 105, 6, 214, 146, 137, 221, 20, 13, 70, 228, 199, 113, 124, 118,
  116, 35, 54, 251, 36,
];

/// Firebase project number / sender id.
const List<int> _firebaseProject = <int>[
  85, 28, 29, 58, 124, 215, 192, 202, 188, 117, 83, 8,
];

String unlockVerdictEndpoint() => unmask(_verdictEndpoint);
String unlockAppsflyerKey() => unmask(_appsflyerKey);
String unlockFirebaseProject() => unmask(_firebaseProject);
String unlockChromeVersion() => unmask(_chromeVersion);
String unlockWebkitVersion() => unmask(_webkitVersion);

/// GCD (Get Conversion Data) retry URL. Returns "" if the base is empty.
String unlockGcdUrl(String appId, String deviceId) {
  final String base = unmask(_gcdBase);
  if (base.isEmpty) return '';
  return '$base$appId?devkey=${unlockAppsflyerKey()}&device_id=$deviceId';
}
