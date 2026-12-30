import 'dart:math';

import '../models/models.dart';

/// Pure deterministic calculation engine for Juodoji Gulbė (Black Swan) card combos.
/// Evaluates played cards left-to-right: `Hand Profit = Base € * Mult x`,
/// applying Boss rules, passive Relics, Golden Parachute, and Margin Call rules.
class ScoringEngine {
  const ScoringEngine();

  /// Margin Call risk threshold (reaching >= 100% wipes the hand profit to 0 €).
  static const int marginCallThreshold = 100;

  /// Risk percentage reset value after a Margin Call occurs.
  static const int postMarginCallRisk = 50;

  /// Risk cap when Golden Parachute saves the player from a Margin Call.
  static const int goldenParachuteRiskCap = 95;

  /// Evaluates [playedCards] left-to-right given [currentRisk], [round], [relics],
  /// and whether [parachuteUsedThisRound] has already been spent.
  HandEvaluation evaluateHand({
    required List<GameCard> playedCards,
    required int currentRisk,
    required RoundConfig round,
    required List<Relic> relics,
    required bool parachuteUsedThisRound,
  }) {
    final hasAlgoBot = relics.any((r) => r.type == RelicType.algoBot);
    final hasParachute = relics.any((r) => r.type == RelicType.goldenParachute);
    final hasCryptoWhale = relics.any((r) => r.type == RelicType.cryptoWhale);

    if (playedCards.isEmpty) {
      return HandEvaluation(
        baseProfit: 0.0,
        multiplier: hasAlgoBot ? 1.5 : 1.0,
        finalProfit: 0.0,
        startingRisk: currentRisk,
        resultingRisk: currentRisk,
        marginCallTriggered: false,
        parachuteSaved: false,
        secAuditPenaltyApplied: false,
        hyperinflationApplied: false,
        riskyCardsPlayed: 0,
      );
    }

    var baseEuro = 0.0;
    var mult = hasAlgoBot ? 1.5 : 1.0;
    var runningRisk = currentRisk;
    var riskyCardsPlayed = 0;
    var hitMarginThreshold = false;
    final hyperinflation = round.bossRule == BossRule.hyperinflation;

    for (final card in playedCards) {
      var cardBase = card.baseProfit;

      // Dynamic Short card bonus based on current running risk %.
      if (card.profitPerCurrentRisk > 0) {
        cardBase += card.profitPerCurrentRisk * runningRisk;
      }

      if (card.isRisky) {
        riskyCardsPlayed += 1;
        if (hasCryptoWhale) {
          cardBase += 400.0;
        }
      }

      // Boss Rule 3: Hyperinflation reduces all cards' Base € by 30%.
      if (hyperinflation) {
        cardBase *= 0.70;
      }

      baseEuro += cardBase;

      if (card.multMultiplier != 1.0) {
        mult *= card.multMultiplier;
      }

      runningRisk = max(0, runningRisk + card.riskDelta);
      if (runningRisk >= marginCallThreshold) {
        hitMarginThreshold = true;
      }
    }

    // Boss Rule 6: SEC Audit halves Mult when >1 risky card is played in a single hand.
    var secAuditPenalty = false;
    if (round.bossRule == BossRule.secAudit && riskyCardsPlayed > 1) {
      mult *= 0.5;
      secAuditPenalty = true;
    }

    var marginCallTriggered = false;
    var parachuteSaved = false;
    int finalRisk;
    double finalProfit;

    if (hitMarginThreshold) {
      if (hasParachute && !parachuteUsedThisRound) {
        // Golden Parachute protects the hand once per round and stops risk at 95%.
        parachuteSaved = true;
        finalRisk = goldenParachuteRiskCap;
        finalProfit = (baseEuro * mult).roundToDouble();
      } else {
        // Margin Call wipes this hand's profit to 0 € and resets risk to 50%.
        marginCallTriggered = true;
        finalProfit = 0.0;
        finalRisk = postMarginCallRisk;
      }
    } else {
      finalProfit = (baseEuro * mult).roundToDouble();
      finalRisk = runningRisk.clamp(0, 100);
    }

    return HandEvaluation(
      baseProfit: baseEuro.roundToDouble(),
      multiplier: double.parse(mult.toStringAsFixed(2)),
      finalProfit: finalProfit,
      startingRisk: currentRisk,
      resultingRisk: finalRisk,
      marginCallTriggered: marginCallTriggered,
      parachuteSaved: parachuteSaved,
      secAuditPenaltyApplied: secAuditPenalty,
      hyperinflationApplied: hyperinflation,
      riskyCardsPlayed: riskyCardsPlayed,
    );
  }
}
