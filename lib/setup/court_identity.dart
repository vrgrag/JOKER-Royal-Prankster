import 'endpoints_public.dart';
import 'vault_strings.dart';

// ============================================================
// COURT IDENTITY — single access point for app-wide constants
// ============================================================
// Identity values are plain literals; endpoints / credentials
// resolve lazily through the codec so plaintext never lands in
// the compiled binary.
// ============================================================

class CourtIdentity {
  CourtIdentity._();

  // ── Identity ─────────────────────────────────────────────
  static const String packageId = 'com.royalprank.royalprankster';
  static const String marketId = 'com.royalprank.royalprankster';
  static const String displayName = 'Royal Prankster';

  // iOS App Store id (unused on Android — kept blank on purpose).
  static const String storeNumericId = '';

  // ── Resolved endpoints / credentials ─────────────────────
  static String get verdictEndpoint => unlockVerdictEndpoint();
  static String get attributionKey => unlockAppsflyerKey();
  static String get messagingProject => unlockFirebaseProject();

  // ── Public URLs (kept plain — non-sensitive) ─────────────
  static const String privacyUrl = kPrivacyPolicyPageUrl;
  static const String helpUrl = kSupportPageUrl;
  static const String homeUrl = kSiteRoot;

  // ── Timing knobs ─────────────────────────────────────────
  /// Re-prompt the push invite this many seconds after a Skip
  /// (3 days per TZ).
  static const int alertInviteCooldown = 3 * 24 * 60 * 60;

  /// Delay before re-querying attribution via GCD when the first
  /// AppsFlyer callback reports a possibly-false Organic status.
  static const int organicRecheckDelay = 5;
}
