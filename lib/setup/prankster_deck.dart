// ============================================================
// PRANKSTER DECK — central asset paths for Royal Prankster
// ============================================================
// Every image reference in the app goes through a constant
// here — never hard-code `Image.asset('assets/…')` at the widget
// layer. This keeps the fingerprint rename below a single-file
// change if the deck is ever reshuffled.
// ============================================================

class PranksterDeck {
  PranksterDeck._();

  static const String _root = 'assets';

  // ── Loading / status backgrounds (orientation-aware) ──
  static const String vertLoading = '$_root/main_bg_vertical.webp';
  static const String horizLoading = '$_root/main_bg_horizontal.webp';
  static const String vertNoSignal = '$_root/Vertical_Nowifi_Screen.webp';
  static const String horizNoSignal = '$_root/no_wifi_horizontal.webp';
  static const String vertAlerts = '$_root/Vertical_Notifications_Screen.webp';
  static const String horizAlerts = '$_root/notification_horizontal_new.webp';

  // ── Arena (native game) ──
  static const String bgVertical = '$_root/main_bg_vertical.webp';
  static const String bgHorizontal = '$_root/main_bg_horizontal.webp';
  static const String jester = '$_root/cartoon_jester.webp';
  static const String board = '$_root/grid_board_dark.webp';
  static const String woodPiece = '$_root/wooden_game_block.webp';
  static const String icePiece = '$_root/Ice_block.webp';
  static const String magnetPiece = '$_root/Magnet_game_block.webp';
  static const String jokerPiece = '$_root/Special_game_block.webp';
  static const String appIcon = '$_root/icon2.png';
  static const String logo = '$_root/Logo.webp';

  /// Images the loading screen should precache before dropping the user
  /// into the arena — keeps first-frame stutter down.
  static const List<String> arenaWarmup = <String>[
    bgVertical,
    bgHorizontal,
    jester,
    board,
    woodPiece,
    icePiece,
    magnetPiece,
    jokerPiece,
    logo,
  ];
}
