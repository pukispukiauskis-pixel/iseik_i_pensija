import 'game_card.dart';
import 'hand_evaluation.dart';
import 'relic.dart';
import 'round_config.dart';

/// Current high-level phase of a Juodoji Gulbė roguelite run.
enum RunPhase {
  playing,
  shop,
  won,
  lost,
}

/// Complete immutable snapshot of an active roguelite run.
class RunState {
  const RunState({
    required this.roundConfig,
    required this.totalRounds,
    required this.roundProfit,
    required this.totalRunProfit,
    required this.handsRemaining,
    required this.maxHands,
    required this.discardsRemaining,
    required this.maxDiscards,
    required this.risk,
    required this.tokens,
    required this.deck,
    required this.drawPile,
    required this.hand,
    required this.discardPile,
    required this.selectedCardUids,
    required this.relics,
    required this.goldenParachuteUsedThisRound,
    required this.shopRelics,
    required this.shopCards,
    required this.phase,
    this.lastEvaluation,
    this.lastEventBanner,
    this.lastTokensEarned = 0,
    this.handsPlayedTotal = 0,
    this.marginCallsTotal = 0,
  });

  final RoundConfig roundConfig;
  final int totalRounds;

  /// Profit accumulated in the current round in EUR.
  final double roundProfit;

  /// Cumulative profit earned across the entire run.
  final double totalRunProfit;

  final int handsRemaining;
  final int maxHands;
  final int discardsRemaining;
  final int maxDiscards;

  /// Current risk meter percentage (0..100). Reaching >= 100 triggers Margin Call.
  final int risk;

  /// Black Market shop currency earned after winning rounds.
  final int tokens;

  /// Master deck of all cards owned by the player in this run.
  final List<GameCard> deck;
  final List<GameCard> drawPile;
  final List<GameCard> hand;
  final List<GameCard> discardPile;

  /// Ordered UIDs of cards currently selected in the player's hand (max 3 for play).
  final List<String> selectedCardUids;

  /// Active passive Relics owned by the player (up to 4).
  final List<Relic> relics;

  /// Tracks whether the once-per-round Golden Parachute shield has already been consumed.
  final bool goldenParachuteUsedThisRound;

  /// Relics currently available for purchase in the Black Market shop.
  final List<Relic> shopRelics;

  /// Upgraded/strong cards currently available for purchase in the Black Market shop.
  final List<GameCard> shopCards;

  final RunPhase phase;

  /// Result of the most recently played hand (for center-stage neon animation).
  final HandEvaluation? lastEvaluation;

  /// Optional Lithuanian feedback banner (e.g. Margin Call, Golden Parachute, Boss notice).
  final String? lastEventBanner;

  final int lastTokensEarned;
  final int handsPlayedTotal;
  final int marginCallsTotal;

  int get roundNumber => roundConfig.roundNumber;
  double get targetProfit => roundConfig.targetProfit;

  double get roundProgress => targetProfit > 0
      ? (roundProfit / targetProfit).clamp(0.0, 1.0)
      : 1.0;

  bool hasRelic(RelicType type) => relics.any((r) => r.type == type);

  RunState copyWith({
    RoundConfig? roundConfig,
    int? totalRounds,
    double? roundProfit,
    double? totalRunProfit,
    int? handsRemaining,
    int? maxHands,
    int? discardsRemaining,
    int? maxDiscards,
    int? risk,
    int? tokens,
    List<GameCard>? deck,
    List<GameCard>? drawPile,
    List<GameCard>? hand,
    List<GameCard>? discardPile,
    List<String>? selectedCardUids,
    List<Relic>? relics,
    bool? goldenParachuteUsedThisRound,
    List<Relic>? shopRelics,
    List<GameCard>? shopCards,
    RunPhase? phase,
    HandEvaluation? lastEvaluation,
    bool clearLastEvaluation = false,
    String? lastEventBanner,
    bool clearLastEventBanner = false,
    int? lastTokensEarned,
    int? handsPlayedTotal,
    int? marginCallsTotal,
  }) {
    return RunState(
      roundConfig: roundConfig ?? this.roundConfig,
      totalRounds: totalRounds ?? this.totalRounds,
      roundProfit: roundProfit ?? this.roundProfit,
      totalRunProfit: totalRunProfit ?? this.totalRunProfit,
      handsRemaining: handsRemaining ?? this.handsRemaining,
      maxHands: maxHands ?? this.maxHands,
      discardsRemaining: discardsRemaining ?? this.discardsRemaining,
      maxDiscards: maxDiscards ?? this.maxDiscards,
      risk: risk ?? this.risk,
      tokens: tokens ?? this.tokens,
      deck: deck ?? this.deck,
      drawPile: drawPile ?? this.drawPile,
      hand: hand ?? this.hand,
      discardPile: discardPile ?? this.discardPile,
      selectedCardUids: selectedCardUids ?? this.selectedCardUids,
      relics: relics ?? this.relics,
      goldenParachuteUsedThisRound:
          goldenParachuteUsedThisRound ?? this.goldenParachuteUsedThisRound,
      shopRelics: shopRelics ?? this.shopRelics,
      shopCards: shopCards ?? this.shopCards,
      phase: phase ?? this.phase,
      lastEvaluation: clearLastEvaluation
          ? null
          : (lastEvaluation ?? this.lastEvaluation),
      lastEventBanner: clearLastEventBanner
          ? null
          : (lastEventBanner ?? this.lastEventBanner),
      lastTokensEarned: lastTokensEarned ?? this.lastTokensEarned,
      handsPlayedTotal: handsPlayedTotal ?? this.handsPlayedTotal,
      marginCallsTotal: marginCallsTotal ?? this.marginCallsTotal,
    );
  }
}
