import 'dart:math';

import 'package:flutter/foundation.dart';

import '../data/data.dart';
import '../models/models.dart';
import 'scoring_engine.dart';

/// Central ChangeNotifier orchestrating a full 9-round Juodoji Gulbė (Black Swan) roguelite run.
class RunController extends ChangeNotifier {
  RunController({
    Random? random,
    ScoringEngine? scoringEngine,
    RunState? initialState,
  })  : _random = random ?? Random(),
        _scoringEngine = scoringEngine ?? const ScoringEngine() {
    _state = initialState ?? _createFreshRunState();
  }

  static const int handSize = 5;
  static const int maxSelectableCards = 3;
  static const int maxHandsPerRound = 4;
  static const int maxDiscardsPerRound = 3;
  static const int maxActiveRelics = 4;

  final Random _random;
  final ScoringEngine _scoringEngine;
  late RunState _state;
  int _shopCardUidCounter = 100;

  RunState get state => _state;
  ScoringEngine get scoringEngine => _scoringEngine;

  /// Selected cards ordered left-to-right as they appear in the player's hand.
  List<GameCard> get selectedCards {
    final selectedSet = _state.selectedCardUids.toSet();
    return _state.hand
        .where((card) => selectedSet.contains(card.uid))
        .toList(growable: false);
  }

  /// Live real-time combo preview for the currently selected cards in hand.
  HandEvaluation get previewEvaluation => _scoringEngine.evaluateHand(
        playedCards: selectedCards,
        currentRisk: _state.risk,
        round: _state.roundConfig,
        relics: _state.relics,
        parachuteUsedThisRound: _state.goldenParachuteUsedThisRound,
      );

  bool get canPlaySelected =>
      _state.phase == RunPhase.playing &&
      _state.handsRemaining > 0 &&
      _state.selectedCardUids.isNotEmpty &&
      _state.selectedCardUids.length <= maxSelectableCards;

  bool get canDiscardSelected =>
      _state.phase == RunPhase.playing &&
      _state.discardsRemaining > 0 &&
      _state.selectedCardUids.isNotEmpty;

  /// Toggles selection of a card in hand (up to 3 cards at a time).
  void toggleCardSelection(String cardUid) {
    if (_state.phase != RunPhase.playing) return;
    final inHand = _state.hand.any((c) => c.uid == cardUid);
    if (!inHand) return;

    final updated = List<String>.from(_state.selectedCardUids);
    if (updated.contains(cardUid)) {
      updated.remove(cardUid);
    } else if (updated.length < maxSelectableCards) {
      updated.add(cardUid);
    } else {
      return;
    }

    _state = _state.copyWith(selectedCardUids: List<String>.unmodifiable(updated));
    notifyListeners();
  }

  /// Clears all selected cards in hand.
  void clearSelection() {
    if (_state.selectedCardUids.isEmpty) return;
    _state = _state.copyWith(selectedCardUids: const <String>[]);
    notifyListeners();
  }

  /// Plays the currently selected 1–3 card combo, updates profit/risk, checks round win/loss,
  /// draws replacement cards, and applies start-of-next-hand Boss / Relic risk modifiers.
  HandEvaluation? playSelectedCards() {
    if (!canPlaySelected) return null;

    final played = selectedCards;
    final playedUids = played.map((c) => c.uid).toSet();

    final evaluation = _scoringEngine.evaluateHand(
      playedCards: played,
      currentRisk: _state.risk,
      round: _state.roundConfig,
      relics: _state.relics,
      parachuteUsedThisRound: _state.goldenParachuteUsedThisRound,
    );

    final remainingHand =
        _state.hand.where((c) => !playedUids.contains(c.uid)).toList();
    final updatedDiscard = <GameCard>[..._state.discardPile, ...played];

    final newRoundProfit = _state.roundProfit + evaluation.finalProfit;
    final newTotalProfit = _state.totalRunProfit + evaluation.finalProfit;
    final newHandsRemaining = _state.handsRemaining - 1;
    final newParachuteUsed =
        _state.goldenParachuteUsedThisRound || evaluation.parachuteSaved;
    final newMarginCalls =
        _state.marginCallsTotal + (evaluation.marginCallTriggered ? 1 : 0);

    String? banner;
    if (evaluation.marginCallTriggered) {
      banner = 'MARGIN CALL! Rizika pasiekė 100% – ėjimo pelnas 0 €, rizika atstatyta į 50%.';
    } else if (evaluation.parachuteSaved) {
      banner = 'AUKSINIS PARAŠIUTAS! Apsaugojo nuo Margin Call – rizika sustabdyta ties 95%.';
    } else if (evaluation.secAuditPenaltyApplied) {
      banner = 'SEC AUDITAS: sužaista >1 rizikinga korta – Mult sumažintas perpus!';
    }

    // Check Round Victory
    if (newRoundProfit >= _state.targetProfit) {
      final isFinalRound = _state.roundNumber >= _state.totalRounds;
      if (isFinalRound) {
        _state = _state.copyWith(
          roundProfit: newRoundProfit,
          totalRunProfit: newTotalProfit,
          handsRemaining: newHandsRemaining,
          risk: evaluation.resultingRisk,
          hand: List<GameCard>.unmodifiable(remainingHand),
          discardPile: List<GameCard>.unmodifiable(updatedDiscard),
          selectedCardUids: const <String>[],
          goldenParachuteUsedThisRound: newParachuteUsed,
          phase: RunPhase.won,
          lastEvaluation: evaluation,
          lastEventBanner: banner,
          clearLastEventBanner: banner == null,
          handsPlayedTotal: _state.handsPlayedTotal + 1,
          marginCallsTotal: newMarginCalls,
        );
      } else {
        // Award Black Market Tokens: 5 + 1 for every remaining hand.
        final tokensEarned = 5 + newHandsRemaining;
        final shopStock = _generateShopStock(_state.relics);

        _state = _state.copyWith(
          roundProfit: newRoundProfit,
          totalRunProfit: newTotalProfit,
          handsRemaining: newHandsRemaining,
          risk: evaluation.resultingRisk,
          tokens: _state.tokens + tokensEarned,
          hand: List<GameCard>.unmodifiable(remainingHand),
          discardPile: List<GameCard>.unmodifiable(updatedDiscard),
          selectedCardUids: const <String>[],
          goldenParachuteUsedThisRound: newParachuteUsed,
          shopRelics: shopStock.relics,
          shopCards: shopStock.cards,
          phase: RunPhase.shop,
          lastEvaluation: evaluation,
          lastEventBanner: banner,
          clearLastEventBanner: banner == null,
          lastTokensEarned: tokensEarned,
          handsPlayedTotal: _state.handsPlayedTotal + 1,
          marginCallsTotal: newMarginCalls,
        );
      }
      notifyListeners();
      return evaluation;
    }

    // Check Bankruptcy / Round Defeat
    if (newHandsRemaining <= 0) {
      _state = _state.copyWith(
        roundProfit: newRoundProfit,
        totalRunProfit: newTotalProfit,
        handsRemaining: 0,
        risk: evaluation.resultingRisk,
        hand: List<GameCard>.unmodifiable(remainingHand),
        discardPile: List<GameCard>.unmodifiable(updatedDiscard),
        selectedCardUids: const <String>[],
        goldenParachuteUsedThisRound: newParachuteUsed,
        phase: RunPhase.lost,
        lastEvaluation: evaluation,
        lastEventBanner: banner ?? 'Nepavyko pasiekti raundo pelno tikslo – bankrotas!',
        handsPlayedTotal: _state.handsPlayedTotal + 1,
        marginCallsTotal: newMarginCalls,
      );
      notifyListeners();
      return evaluation;
    }

    // Round continues: refill hand to 5 cards and apply start-of-next-hand modifiers.
    final drawResult = _refillHand(
      currentHand: remainingHand,
      drawPile: _state.drawPile,
      discardPile: updatedDiscard,
    );

    final nextHandRisk = _applyStartOfHandRiskModifiers(
      baseRisk: evaluation.resultingRisk,
      round: _state.roundConfig,
      relics: _state.relics,
    );

    _state = _state.copyWith(
      roundProfit: newRoundProfit,
      totalRunProfit: newTotalProfit,
      handsRemaining: newHandsRemaining,
      risk: nextHandRisk,
      drawPile: drawResult.drawPile,
      hand: drawResult.hand,
      discardPile: drawResult.discardPile,
      selectedCardUids: const <String>[],
      goldenParachuteUsedThisRound: newParachuteUsed,
      lastEvaluation: evaluation,
      lastEventBanner: banner,
      clearLastEventBanner: banner == null,
      handsPlayedTotal: _state.handsPlayedTotal + 1,
      marginCallsTotal: newMarginCalls,
    );
    notifyListeners();
    return evaluation;
  }

  /// Discards selected cards and draws replacements up to 5 cards in hand.
  bool discardSelectedCards() {
    if (!canDiscardSelected) return false;

    final discardUids = _state.selectedCardUids.toSet();
    final discarded =
        _state.hand.where((c) => discardUids.contains(c.uid)).toList();
    final remainingHand =
        _state.hand.where((c) => !discardUids.contains(c.uid)).toList();
    final updatedDiscard = <GameCard>[..._state.discardPile, ...discarded];

    final drawResult = _refillHand(
      currentHand: remainingHand,
      drawPile: _state.drawPile,
      discardPile: updatedDiscard,
    );

    _state = _state.copyWith(
      discardsRemaining: _state.discardsRemaining - 1,
      drawPile: drawResult.drawPile,
      hand: drawResult.hand,
      discardPile: drawResult.discardPile,
      selectedCardUids: const <String>[],
      clearLastEventBanner: true,
    );
    notifyListeners();
    return true;
  }

  /// Buys a passive Relic in the Black Market shop (up to 4 relics active).
  String? buyShopRelic(RelicType type) {
    if (_state.phase != RunPhase.shop) {
      return 'Parduotuvė šiuo metu uždaryta.';
    }
    if (_state.relics.length >= maxActiveRelics) {
      return 'Pasiektas maksimalus artefaktų skaičius ($maxActiveRelics).';
    }
    if (_state.hasRelic(type)) {
      return 'Šį artefaktą jau turite.';
    }

    final idx = _state.shopRelics.indexWhere((r) => r.type == type);
    if (idx == -1) {
      return 'Artefaktas parduotuvėje nerastas.';
    }

    final relic = _state.shopRelics[idx];
    if (_state.tokens < relic.cost) {
      return 'Nepakanka žetonų (reikia ${relic.cost}).';
    }

    final updatedRelics = List<Relic>.unmodifiable(<Relic>[..._state.relics, relic]);
    final remainingShop = List<Relic>.from(_state.shopRelics)..removeAt(idx);

    _state = _state.copyWith(
      tokens: _state.tokens - relic.cost,
      relics: updatedRelics,
      shopRelics: List<Relic>.unmodifiable(remainingShop),
    );
    notifyListeners();
    return null;
  }

  /// Buys a stronger card in the Black Market shop and adds it permanently to the run deck.
  String? buyShopCard(String cardUid) {
    if (_state.phase != RunPhase.shop) {
      return 'Parduotuvė šiuo metu uždaryta.';
    }
    final idx = _state.shopCards.indexWhere((c) => c.uid == cardUid);
    if (idx == -1) {
      return 'Korta parduotuvėje nerasta.';
    }

    final card = _state.shopCards[idx];
    if (_state.tokens < card.shopCost) {
      return 'Nepakanka žetonų (reikia ${card.shopCost}).';
    }

    final updatedDeck = List<GameCard>.unmodifiable(<GameCard>[..._state.deck, card]);
    final remainingShop = List<GameCard>.from(_state.shopCards)..removeAt(idx);

    _state = _state.copyWith(
      tokens: _state.tokens - card.shopCost,
      deck: updatedDeck,
      shopCards: List<GameCard>.unmodifiable(remainingShop),
    );
    notifyListeners();
    return null;
  }

  /// Exits the Black Market shop and begins the next round (2..9).
  void startNextRound() {
    if (_state.phase != RunPhase.shop) return;

    final nextRoundNumber = _state.roundNumber + 1;
    final nextConfig = RoundsCatalog.forRound(nextRoundNumber);

    final shuffled = List<GameCard>.from(_state.deck)..shuffle(_random);
    final drawResult = _refillHand(
      currentHand: const <GameCard>[],
      drawPile: shuffled,
      discardPile: const <GameCard>[],
    );

    final startRisk = _applyStartOfHandRiskModifiers(
      baseRisk: 0,
      round: nextConfig,
      relics: _state.relics,
    );

    _state = _state.copyWith(
      roundConfig: nextConfig,
      roundProfit: 0.0,
      handsRemaining: maxHandsPerRound,
      discardsRemaining: maxDiscardsPerRound,
      risk: startRisk,
      drawPile: drawResult.drawPile,
      hand: drawResult.hand,
      discardPile: drawResult.discardPile,
      selectedCardUids: const <String>[],
      goldenParachuteUsedThisRound: false,
      shopRelics: const <Relic>[],
      shopCards: const <GameCard>[],
      phase: RunPhase.playing,
      clearLastEvaluation: true,
      lastEventBanner: nextConfig.isBoss
          ? '${nextConfig.bossTitle}: ${nextConfig.bossDescription}'
          : null,
      clearLastEventBanner: !nextConfig.isBoss,
    );
    notifyListeners();
  }

  /// Starts a completely fresh Round 1 run with the default 18-card deck.
  void startNewRun() {
    _shopCardUidCounter = 100;
    _state = _createFreshRunState();
    notifyListeners();
  }

  RunState _createFreshRunState() {
    final deck = CardsCatalog.createStartingDeck();
    final shuffled = List<GameCard>.from(deck)..shuffle(_random);
    final drawResult = _refillHand(
      currentHand: const <GameCard>[],
      drawPile: shuffled,
      discardPile: const <GameCard>[],
    );

    return RunState(
      roundConfig: RoundsCatalog.forRound(1),
      totalRounds: RoundsCatalog.rounds.length,
      roundProfit: 0.0,
      totalRunProfit: 0.0,
      handsRemaining: maxHandsPerRound,
      maxHands: maxHandsPerRound,
      discardsRemaining: maxDiscardsPerRound,
      maxDiscards: maxDiscardsPerRound,
      risk: 0,
      tokens: 0,
      deck: List<GameCard>.unmodifiable(deck),
      drawPile: drawResult.drawPile,
      hand: drawResult.hand,
      discardPile: drawResult.discardPile,
      selectedCardUids: const <String>[],
      relics: const <Relic>[],
      goldenParachuteUsedThisRound: false,
      shopRelics: const <Relic>[],
      shopCards: const <GameCard>[],
      phase: RunPhase.playing,
    );
  }

  int _applyStartOfHandRiskModifiers({
    required int baseRisk,
    required RoundConfig round,
    required List<Relic> relics,
  }) {
    var updated = baseRisk;
    if (relics.any((r) => r.type == RelicType.coolMind)) {
      updated = max(0, updated - 10);
    }
    if (round.bossRule == BossRule.blackSwan) {
      updated = min(99, updated + 15);
    }
    return updated.clamp(0, 99);
  }

  _DrawResult _refillHand({
    required List<GameCard> currentHand,
    required List<GameCard> drawPile,
    required List<GameCard> discardPile,
  }) {
    final nextHand = List<GameCard>.from(currentHand);
    final nextDraw = List<GameCard>.from(drawPile);
    final nextDiscard = List<GameCard>.from(discardPile);

    while (nextHand.length < handSize) {
      if (nextDraw.isEmpty) {
        if (nextDiscard.isEmpty) break;
        nextDraw.addAll(nextDiscard);
        nextDiscard.clear();
        nextDraw.shuffle(_random);
      }
      nextHand.add(nextDraw.removeLast());
    }

    return _DrawResult(
      hand: List<GameCard>.unmodifiable(nextHand),
      drawPile: List<GameCard>.unmodifiable(nextDraw),
      discardPile: List<GameCard>.unmodifiable(nextDiscard),
    );
  }

  _ShopStock _generateShopStock(List<Relic> ownedRelics) {
    final ownedTypes = ownedRelics.map((r) => r.type).toSet();
    final availableRelics = RelicsCatalog.all
        .where((r) => !ownedTypes.contains(r.type))
        .toList()
      ..shuffle(_random);
    final offeredRelics = availableRelics.take(2).toList(growable: false);

    final builders = List<GameCard Function(String)>.from(
      CardsCatalog.blackMarketCardBuilders,
    )..shuffle(_random);
    final offeredCards = builders
        .take(3)
        .map((builder) => builder('shop_${_shopCardUidCounter++}'))
        .toList(growable: false);

    return _ShopStock(
      relics: List<Relic>.unmodifiable(offeredRelics),
      cards: List<GameCard>.unmodifiable(offeredCards),
    );
  }
}

class _DrawResult {
  const _DrawResult({
    required this.hand,
    required this.drawPile,
    required this.discardPile,
  });

  final List<GameCard> hand;
  final List<GameCard> drawPile;
  final List<GameCard> discardPile;
}

class _ShopStock {
  const _ShopStock({
    required this.relics,
    required this.cards,
  });

  final List<Relic> relics;
  final List<GameCard> cards;
}
