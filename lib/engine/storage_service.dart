import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/models.dart';

/// Complete serializable snapshot of an in-progress game session,
/// including custom player profile, board position, dice state, and AI opponents.
class GameSnapshot {
  GameSnapshot({
    required this.player,
    required this.assets,
    required this.marketPhase,
    required this.positionCounter,
    PlayerProfile? profile,
    String? lastCityLocationId,
    int? boardPosition,
    int? lastDiceRoll,
    List<AiOpponent>? aiOpponents,
  })  : profile = profile ?? player.profile,
        lastCityLocationId = lastCityLocationId ?? player.lastCityLocationId,
        boardPosition = boardPosition ?? player.boardPosition,
        lastDiceRoll = lastDiceRoll ?? player.lastDiceRoll,
        aiOpponents = aiOpponents ?? player.aiOpponents;

  final PlayerState player;
  final List<Asset> assets;
  final MarketPhase marketPhase;
  final int positionCounter;

  /// Custom player profile (name, avatar style, starting monthly salary/expenses/cash).
  final PlayerProfile profile;

  /// Last visited building/location ID on the 2D city map.
  final String lastCityLocationId;

  /// Current player tile index (0..15) on the 16-tile game board.
  final int boardPosition;

  /// Most recent dice roll value (1..6, or 0 before first roll).
  final int lastDiceRoll;

  /// Persisted positions and passive income progress of the 2 AI rivals.
  final List<AiOpponent> aiOpponents;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'version': 3,
      'profile': profile.toJson(),
      'lastCityLocationId': lastCityLocationId,
      'boardPosition': boardPosition,
      'lastDiceRoll': lastDiceRoll,
      'aiOpponents':
          aiOpponents.map((ai) => ai.toJson()).toList(growable: false),
      'player': player
          .copyWith(
            profile: profile,
            lastCityLocationId: lastCityLocationId,
            boardPosition: boardPosition,
            lastDiceRoll: lastDiceRoll,
            aiOpponents: aiOpponents,
          )
          .toJson(),
      'assets': assets.map((a) => a.toJson()).toList(growable: false),
      'marketPhase': marketPhase.toJson(),
      'positionCounter': positionCounter,
    };
  }

  factory GameSnapshot.fromJson(Map<String, dynamic> json) {
    final rawAssets = json['assets'] as List<dynamic>? ?? const <dynamic>[];
    final parsedPlayer =
        PlayerState.fromJson(json['player'] as Map<String, dynamic>);
    final profileJson = json['profile'] as Map<String, dynamic>?;
    final parsedProfile = profileJson != null
        ? PlayerProfile.fromJson(profileJson)
        : parsedPlayer.profile;
    final parsedLocation = (json['lastCityLocationId'] as String?) ??
        parsedPlayer.lastCityLocationId;
    final parsedBoardPos = (json['boardPosition'] as num?)?.toInt() ??
        parsedPlayer.boardPosition;
    final parsedDice =
        (json['lastDiceRoll'] as num?)?.toInt() ?? parsedPlayer.lastDiceRoll;

    final rawAi = json['aiOpponents'] as List<dynamic>?;
    final parsedAi = rawAi != null
        ? rawAi
            .map((item) => AiOpponent.fromJson(item as Map<String, dynamic>))
            .toList(growable: false)
        : parsedPlayer.aiOpponents;

    return GameSnapshot(
      player: parsedPlayer.copyWith(
        profile: parsedProfile,
        lastCityLocationId: parsedLocation,
        boardPosition: parsedBoardPos,
        lastDiceRoll: parsedDice,
        aiOpponents: parsedAi,
      ),
      assets: rawAssets
          .map((item) => Asset.fromJson(item as Map<String, dynamic>))
          .toList(growable: false),
      marketPhase: MarketPhase.fromJson(json['marketPhase'] as String?),
      positionCounter: (json['positionCounter'] as num?)?.toInt() ?? 0,
      profile: parsedProfile,
      lastCityLocationId: parsedLocation,
      boardPosition: parsedBoardPos,
      lastDiceRoll: parsedDice,
      aiOpponents: parsedAi,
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
