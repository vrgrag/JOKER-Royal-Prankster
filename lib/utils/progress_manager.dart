import 'package:shared_preferences/shared_preferences.dart';

class ProgressManager {
  static const _key = 'unlocked_level';

  static Future<int> unlockedLevel() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_key) ?? 1;
  }

  static Future<void> setUnlockedLevel(int value) async {
    final prefs = await SharedPreferences.getInstance();
    final current = prefs.getInt(_key) ?? 1;
    if (value > current) {
      await prefs.setInt(_key, value);
    }
  }

  static Future<void> resetProgress() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }
}
