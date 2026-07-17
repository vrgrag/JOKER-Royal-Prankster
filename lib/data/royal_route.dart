/// Which surface the shell locked onto for this install.
///
/// * [portal]  — returning user previously routed to the WebView.
/// * [arena]   — returning user previously routed to the native game.
/// * [pending] — first launch, verdict not yet received.
enum RoyalRoute {
  portal,
  arena,
  pending;

  static RoyalRoute decode(String? raw) {
    switch (raw) {
      case 'portal':
        return RoyalRoute.portal;
      case 'arena':
        return RoyalRoute.arena;
      default:
        return RoyalRoute.pending;
    }
  }

  String encode() => name;
}
