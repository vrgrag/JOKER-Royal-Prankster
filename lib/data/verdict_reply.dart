/// Decoded response from the verdict (config) endpoint.
///
/// Backend wire format is `{ ok, url, expires, message }`; the fields
/// are renamed here but the JSON keys are mapped verbatim so the
/// backend contract is preserved intact.
class VerdictReply {
  const VerdictReply({
    required this.allowed,
    this.portal,
    this.note,
    this.expiresAt,
  });

  /// Backend `ok` — true means show the WebView with [portal].
  final bool allowed;

  /// Backend `url` — the WebView content URL.
  final String? portal;

  /// Backend `message` — diagnostic text (e.g. "organic").
  final String? note;

  /// Backend `expires` — unix seconds after which [portal] must be
  /// refreshed.
  final int? expiresAt;

  factory VerdictReply.fromMap(Map<String, dynamic> map) {
    return VerdictReply(
      allowed: map['ok'] as bool? ?? false,
      portal: map['url'] as String?,
      note: map['message'] as String?,
      expiresAt: map['expires'] as int?,
    );
  }

  factory VerdictReply.failure(String note) =>
      VerdictReply(allowed: false, note: note);

  bool get hasPortal => portal != null && portal!.isNotEmpty;
}
