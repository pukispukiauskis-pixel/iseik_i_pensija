import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/models.dart';

/// Complete serializable snapshot of an in-progress game session.
class GameSnapshot {
  const GameSnapshot({
    required this.player,
    required this.assets,
    required this.marketPhase,
    required this.positionCounter,
  });

  final PlayerState player;
  final List<Asset> assets;
  final MarketPhase marketPhase;
  final int positionCounter;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'version': 1,
      'player': player.toJson(),
      'assets': assets.map((a) => a.toJson()).toList(growable: false),
      'marketPhase': marketPhase.toJson(),
      'positionCounter': positionCounter,
    };
  }

  factory GameSnapshot.fromJson(Map<String, dynamic> json) {
    final rawAssets = json['assets'] as List<dynamic>? ?? const <dynamic>[];
    return GameSnapshot(
      player: PlayerState.fromJson(json['player'] as Map<String, dynamic>),
      assets: rawAssets
          .map((item) => Asset.fromJson(item as Map<String, dynamic>))
          .toList(growable: false),
      marketPhase: MarketPhase.fromJson(json['marketPhase'] as String?),
      positionCounter: (json['positionCounter'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Persists and restores the full game snapshot in JSON format via SharedPreferences.
class StorageService {
  const StorageService({
    this.storageKey = defaultStorageKey,
  });

  static const String defaultStorageKey = 'iseik_i_pensija_save_v1';

  final String storageKey;

  /// Saves [snapshot] as JSON into SharedPreferences.
  Future<void> saveGame(GameSnapshot snapshot) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(snapshot.toJson());
    await prefs.setString(storageKey, encoded);
  }

  /// Loads and decodes a previously saved [GameSnapshot], or returns null if none/corrupt.
  Future<GameSnapshot?> loadGame() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(storageKey);
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      return GameSnapshot.fromJson(decoded);
    } catch (_) {
      return null;
    }
  }

  /// Deletes any persisted game progress.
  Future<void> clearSave() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(storageKey);
  }
}
