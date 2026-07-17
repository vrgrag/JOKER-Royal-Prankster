import 'package:shared_preferences/shared_preferences.dart';

/// Tracks how far the player advanced through the arena.
class ProgressBook {
  static const _key = 'arena_top';

  static Future<int> topUnlocked() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_key) ?? 1;
  }

  static Future<void> markCleared(int level) async {
    final prefs = await SharedPreferences.getInstance();
    final current = prefs.getInt(_key) ?? 1;
    if (level > current) await prefs.setInt(_key, level);
  }
}
