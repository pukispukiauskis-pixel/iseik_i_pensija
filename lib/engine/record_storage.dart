import 'package:shared_preferences/shared_preferences.dart';

/// Persists and restores the player's all-time highest balance (`bestBalance`).
class RecordStorage {
  const RecordStorage({
    this.storageKey = defaultKey,
  });

  static const String defaultKey = 'kripto_banga_best_balance_v2';

  final String storageKey;

  Future<double> loadBestBalance({double fallback = 1000.0}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getDouble(storageKey) ?? fallback;
    } catch (_) {
      return fallback;
    }
  }

  Future<void> saveBestBalance(double bestBalance) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(storageKey, bestBalance);
    } catch (_) {
      // Ignore storage errors gracefully so arcade gameplay never interrupts.
    }
  }
}
