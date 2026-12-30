import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:iseik_i_pensija/data/data.dart';
import 'package:iseik_i_pensija/engine/engine.dart';
import 'package:iseik_i_pensija/models/models.dart';
import 'package:iseik_i_pensija/ui/app_theme.dart';
import 'package:iseik_i_pensija/ui/game_screen.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const scoring = ScoringEngine();

  group('ScoringEngine - Combos, Margin Call, Relics & Bosses', () {
    test('calculates card combo left-to-right (Base EUR * Mult x)', () {
      // Mėlynieji žetonai (+900 €, +5%) + 5x Svertas (x2.0, +25%) + Short (+30 €/risk%, +10%)
      // Left-to-right:
      // 1) Blue chips: base = 900, risk = 5
      // 2) 5x Leverage: mult = 2.0, risk = 30
      // 3) Short (at risk 30): base += 30 * 30 = 900 => base = 1800, risk = 40
      // Final profit: 1800 * 2.0 = 3600 €
      final eval = scoring.evaluateHand(
        playedCards: [
          CardsCatalog.blueChips('c1'),
          CardsCatalog.leverage5x('c2'),
          CardsCatalog.shortPosition('c3'),
        ],
        currentRisk: 0,
        round: RoundsCatalog.forRound(1),
        relics: const <Relic>[],
        parachuteUsedThisRound: false,
      );

      expect(eval.baseProfit, closeTo(1800.0, 1e-9));
      expect(eval.multiplier, closeTo(2.0, 1e-9));
      expect(eval.finalProfit, closeTo(3600.0, 1e-9));
      expect(eval.resultingRisk, 40);
      expect(eval.marginCallTriggered, isFalse);
    });

    test('triggers Margin Call (0 EUR profit, risk resets to 50%) when risk >= 100%', () {
      // Starting risk 65% + 10x Kripto Svertas (+45%) = 110% >= 100% => Margin Call!
      final eval = scoring.evaluateHand(
        playedCards: [
          CardsCatalog.startupExit('c1'),
          CardsCatalog.crypto10x('c2'),
        ],
        currentRisk: 65,
        round: RoundsCatalog.forRound(1),
        relics: const <Relic>[],
        parachuteUsedThisRound: false,
      );

      expect(eval.marginCallTriggered, isTrue);
      expect(eval.parachuteSaved, isFalse);
      expect(eval.finalProfit, closeTo(0.0, 1e-9));
      expect(eval.resultingRisk, 50);
    });

    test('Auksinis parašiutas relic saves once per round from Margin Call (caps risk at 95%)', () {
      final cards = [
        CardsCatalog.startupExit('c1'), // +2000 €, +30% risk
        CardsCatalog.crypto10x('c2'), // x3.5 Mult, +45% risk
      ];

      // First trigger in round: saved by Golden Parachute!
      final savedEval = scoring.evaluateHand(
        playedCards: cards,
        currentRisk: 60,
        round: RoundsCatalog.forRound(1),
        relics: const [RelicsCatalog.goldenParachute],
        parachuteUsedThisRound: false,
      );

      expect(savedEval.marginCallTriggered, isFalse);
      expect(savedEval.parachuteSaved, isTrue);
      expect(savedEval.resultingRisk, 95);
      expect(savedEval.finalProfit, closeTo(7000.0, 1e-9));

      // Second trigger in same round (parachute already spent): Margin Call occurs.
      final secondEval = scoring.evaluateHand(
        playedCards: [CardsCatalog.blueChips('c3')], // +5% at 95% => 100%
        currentRisk: 95,
        round: RoundsCatalog.forRound(1),
        relics: const [RelicsCatalog.goldenParachute],
        parachuteUsedThisRound: true,
      );

      expect(secondEval.marginCallTriggered, isTrue);
      expect(secondEval.finalProfit, closeTo(0.0, 1e-9));
      expect(secondEval.resultingRisk, 50);
    });

    test('Boss Round 3 (Hiperinfliacija) reduces all cards Base EUR by 30%', () {
      // Startuolio išėjimas (+2000 €) * 0.70 = 1400 € Base; * 5x Svertas (x2.0) = 2800 €.
      final eval = scoring.evaluateHand(
        playedCards: [
          CardsCatalog.startupExit('c1'),
          CardsCatalog.leverage5x('c2'),
        ],
        currentRisk: 0,
        round: RoundsCatalog.forRound(3),
        relics: const <Relic>[],
        parachuteUsedThisRound: false,
      );

      expect(eval.hyperinflationApplied, isTrue);
      expect(eval.baseProfit, closeTo(1400.0, 1e-9));
      expect(eval.multiplier, closeTo(2.0, 1e-9));
      expect(eval.finalProfit, closeTo(2800.0, 1e-9));
    });

    test('Boss Round 6 (SEC Auditas) halves Mult when >1 risky card is played', () {
      // Both cards have riskDelta > 0 => Mult (2.0) is halved to 1.0.
      final eval = scoring.evaluateHand(
        playedCards: [
          CardsCatalog.insiderTip('c1'), // +1200 €, +15%
          CardsCatalog.leverage5x('c2'), // x2.0, +25%
        ],
        currentRisk: 0,
        round: RoundsCatalog.forRound(6),
        relics: const <Relic>[],
        parachuteUsedThisRound: false,
      );

      expect(eval.secAuditPenaltyApplied, isTrue);
      expect(eval.multiplier, closeTo(1.0, 1e-9));
      expect(eval.finalProfit, closeTo(1200.0, 1e-9));
    });

    test('Algoritminis botas (+0.5x Mult) and Kripto banginis (+400 EUR per risky card) apply properly', () {
      final eval = scoring.evaluateHand(
        playedCards: [
          CardsCatalog.blueChips('c1'), // +900 + 400 (whale) = 1300
          CardsCatalog.dividendCheck('c2'), // +600 (0% risk, no whale bonus) = 1900
        ],
        currentRisk: 0,
        round: RoundsCatalog.forRound(1),
        relics: const [RelicsCatalog.algoBot, RelicsCatalog.cryptoWhale],
        parachuteUsedThisRound: false,
      );

      expect(eval.baseProfit, closeTo(1900.0, 1e-9));
      expect(eval.multiplier, closeTo(1.5, 1e-9));
      expect(eval.finalProfit, closeTo(2850.0, 1e-9));
    });
  });

  group('RunController - Rounds, Shop, Boss 9 & Catalog', () {
    test('starting deck contains all 12 unique card templates and draws 5 cards', () {
      final controller = RunController(random: Random(1));
      final uniqueTemplates =
          controller.state.deck.map((c) => c.templateId).toSet();

      expect(uniqueTemplates.length, 12);
      expect(controller.state.hand, hasLength(5));
      expect(controller.state.handsRemaining, 4);
      expect(controller.state.discardsRemaining, 3);
      expect(controller.state.targetProfit, 2500.0);
    });

    test('winning a round awards 5 + remaining hands Tokens and opens Black Market shop', () {
      final initialDeck = CardsCatalog.createStartingDeck();
      final customHand = [
        CardsCatalog.startupExit('h1'), // +2000 €
        CardsCatalog.leverage5x('h2'), // x2.0 => 4000 € >= 2500 € target!
        CardsCatalog.dividendCheck('h3'),
        CardsCatalog.rentalIncome('h4'),
        CardsCatalog.hedgePolicy('h5'),
      ];

      final controller = RunController(
        random: Random(2),
        initialState: RunState(
          roundConfig: RoundsCatalog.forRound(1),
          totalRounds: 9,
          roundProfit: 0.0,
          totalRunProfit: 0.0,
          handsRemaining: 4,
          maxHands: 4,
          discardsRemaining: 3,
          maxDiscards: 3,
          risk: 0,
          tokens: 0,
          deck: initialDeck,
          drawPile: initialDeck,
          hand: customHand,
          discardPile: const <GameCard>[],
          selectedCardUids: const <String>[],
          relics: const <Relic>[],
          goldenParachuteUsedThisRound: false,
          shopRelics: const <Relic>[],
          shopCards: const <GameCard>[],
          phase: RunPhase.playing,
        ),
      );

      controller.toggleCardSelection('h1');
      controller.toggleCardSelection('h2');
      controller.playSelectedCards();

      // Won on Hand 1 -> 3 hands remaining -> 5 + 3 = 8 Tokens earned!
      expect(controller.state.phase, RunPhase.shop);
      expect(controller.state.tokens, 8);
      expect(controller.state.lastTokensEarned, 8);
      expect(controller.state.shopRelics, isNotEmpty);
      expect(controller.state.shopCards, isNotEmpty);

      // Buy a relic and proceed to Round 2.
      final firstRelic = controller.state.shopRelics.first;
      expect(controller.buyShopRelic(firstRelic.type), isNull);
      expect(controller.state.hasRelic(firstRelic.type), isTrue);

      controller.startNextRound();
      expect(controller.state.phase, RunPhase.playing);
      expect(controller.state.roundNumber, 2);
      expect(controller.state.targetProfit, 4500.0);
      expect(controller.state.handsRemaining, 4);
      expect(controller.state.hand, hasLength(5));
    });

    test('Round 9 Boss (Juodoji Gulbė) raises risk +15% at start of each hand', () {
      final deck = CardsCatalog.createStartingDeck();
      final controller = RunController(
        random: Random(3),
        initialState: RunState(
          roundConfig: RoundsCatalog.forRound(8),
          totalRounds: 9,
          roundProfit: 80000.0,
          totalRunProfit: 80000.0,
          handsRemaining: 2,
          maxHands: 4,
          discardsRemaining: 3,
          maxDiscards: 3,
          risk: 0,
          tokens: 10,
          deck: deck,
          drawPile: const <GameCard>[],
          hand: const <GameCard>[],
          discardPile: const <GameCard>[],
          selectedCardUids: const <String>[],
          relics: const <Relic>[],
          goldenParachuteUsedThisRound: false,
          shopRelics: const <Relic>[],
          shopCards: const <GameCard>[],
          phase: RunPhase.shop,
        ),
      );

      controller.startNextRound();
      expect(controller.state.roundNumber, 9);
      expect(controller.state.roundConfig.bossRule, BossRule.blackSwan);
      // Hand 1 on Round 9 automatically adds +15% risk.
      expect(controller.state.risk, 15);
    });
  });

  group('GameScreen Widget Tests', () {
    testWidgets('GameScreen renders OLED UI, selects cards, plays hand, and fits mobile & desktop',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final controller = RunController(random: Random(10));

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: GameScreen(controller: controller),
        ),
      );

      expect(find.textContaining('JUODOJI GULBĖ'), findsOneWidget);
      expect(find.textContaining('Raundas 1 / 9'), findsOneWidget);
      expect(find.text('SUŽAISTI (0/3)'), findsOneWidget);
      expect(find.textContaining('PAKEISTI KORTAS'), findsOneWidget);
      expect(find.text('BASE €'), findsOneWidget);
      expect(find.text('MULT x'), findsOneWidget);
      expect(find.text('PELNAS €'), findsOneWidget);

      // Select first card in hand -> button updates to SUŽAISTI (1/3).
      final firstCardName = controller.state.hand.first.name;
      await tester.tap(find.text(firstCardName).first);
      await tester.pump();
      expect(find.text('SUŽAISTI (1/3)'), findsOneWidget);

      // Play the selected card -> handsRemaining decrements 4 -> 3.
      await tester.tap(find.text('SUŽAISTI (1/3)'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(controller.state.handsRemaining, 3);

      // Let burst timer finish cleanly before switching to wide desktop viewport.
      await tester.pump(const Duration(milliseconds: 950));
      tester.view.physicalSize = const Size(1280, 800);
      await tester.pump();
      expect(find.text('SUŽAISTI (0/3)'), findsOneWidget);
    });
  });
}
