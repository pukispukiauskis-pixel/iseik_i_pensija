import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:iseik_i_pensija/data/data.dart';
import 'package:iseik_i_pensija/engine/engine.dart';
import 'package:iseik_i_pensija/models/models.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('MarketEngine', () {
    test('Markov transition probabilities sum to 1.0 for every phase', () {
      for (final entry in MarketEngine.transitionMatrix.entries) {
        final sum = entry.value.values.fold<double>(0.0, (a, b) => a + b);
        expect(sum, closeTo(1.0, 1e-9), reason: 'Phase ${entry.key}');
      }
    });

    test('simulateNextQuarter always generates valid quarterLow and quarterHigh wicks', () {
      final engine = MarketEngine(random: Random(42));
      var assets = createInitialAssets();

      for (final phase in MarketPhase.values) {
        assets = engine.simulateNextQuarter(assets, overridePhase: phase);
        expect(engine.currentPhase, phase);

        for (final asset in assets) {
          final bodyLow = min(asset.previousPrice, asset.price);
          final bodyHigh = max(asset.previousPrice, asset.price);

          expect(asset.price, greaterThan(0.0));
          expect(asset.quarterLow, lessThanOrEqualTo(bodyLow));
          expect(asset.quarterHigh, greaterThanOrEqualTo(bodyHigh));
          expect(asset.quarterLow, lessThan(asset.quarterHigh));
        }
      }
    });
  });

  group('FuturesEngine - Liquidation & Funding', () {
    const futuresEngine = FuturesEngine();

    Asset sampleAsset({
      double price = 1000.0,
      double? quarterLow,
      double? quarterHigh,
    }) {
      return Asset(
        id: 'reit_fund',
        name: 'NT Nuomos fondas',
        ticker: 'REIT',
        assetClass: AssetClass.realEstateFund,
        price: price,
        previousPrice: 1000.0,
        quarterLow: quarterLow ?? price,
        quarterHigh: quarterHigh ?? price,
        beta: 0.7,
        volatility: 0.04,
        quarterlyYield: 0.018,
        yieldLabel: 'Nuomos grąža',
      );
    }

    test('calculates Long and Short liquidation prices and 0.06% open fee accurately', () {
      final asset = sampleAsset(price: 1000.0);

      // 10x leverage with 100 EUR margin => 1000 EUR notional, qty = 1.0, MMR = 0.5% => MM = 5 EUR.
      // Long liq = 1000 - (100 - 5) / 1 = 905.0
      final longOpen = futuresEngine.openPosition(
        id: 'long_1',
        asset: asset,
        side: PositionSide.long,
        margin: 100.0,
        leverage: 10,
        openedQuarter: 1,
      );
      expect(longOpen.openFee, closeTo(0.60, 1e-9));
      expect(longOpen.totalCashRequired, closeTo(100.60, 1e-9));
      expect(longOpen.position.liquidationPrice, closeTo(905.0, 1e-9));

      // Short liq = 1000 + (100 - 5) / 1 = 1095.0
      final shortOpen = futuresEngine.openPosition(
        id: 'short_1',
        asset: asset,
        side: PositionSide.short,
        margin: 100.0,
        leverage: 10,
        openedQuarter: 1,
      );
      expect(shortOpen.openFee, closeTo(0.60, 1e-9));
      expect(shortOpen.position.liquidationPrice, closeTo(1095.0, 1e-9));
    });

    test('liquidates Long position via quarterLow wick even if closing price recovers', () {
      final asset = sampleAsset(price: 1000.0);
      final longPos = futuresEngine
          .openPosition(
            id: 'long_wick',
            asset: asset,
            side: PositionSide.long,
            margin: 100.0,
            leverage: 10,
            openedQuarter: 1,
          )
          .position;

      // Closing price recovered to 980, but intra-quarter spike dropped to 900 <= 905.
      final nextAsset = sampleAsset(
        price: 980.0,
        quarterLow: 900.0,
        quarterHigh: 1020.0,
      );

      final result = futuresEngine.processQuarter(
        positions: [longPos],
        assetsById: {nextAsset.id: nextAsset},
      );

      expect(result.survivingPositions, isEmpty);
      expect(result.liquidatedPositions, hasLength(1));
      expect(result.liquidatedPositions.first.id, 'long_wick');
      expect(
        result.realizedPnlFromLiquidations,
        closeTo(-(longPos.initialMargin + longPos.openFee), 1e-9),
      );
    });

    test('liquidates Short position via quarterHigh wick even if closing price drops back', () {
      final asset = sampleAsset(price: 1000.0);
      final shortPos = futuresEngine
          .openPosition(
            id: 'short_wick',
            asset: asset,
            side: PositionSide.short,
            margin: 100.0,
            leverage: 10,
            openedQuarter: 1,
          )
          .position;

      // Closing price returned to 1010, but intra-quarter spike hit 1100 >= 1095.
      final nextAsset = sampleAsset(
        price: 1010.0,
        quarterLow: 990.0,
        quarterHigh: 1100.0,
      );

      final result = futuresEngine.processQuarter(
        positions: [shortPos],
        assetsById: {nextAsset.id: nextAsset},
      );

      expect(result.survivingPositions, isEmpty);
      expect(result.liquidatedPositions, hasLength(1));
      expect(result.liquidatedPositions.first.id, 'short_wick');
    });

    test('deducts 1.5% quarterly funding fee from margin and tightens dynamic liquidation price', () {
      final asset = sampleAsset(price: 1000.0);
      final longPos = futuresEngine
          .openPosition(
            id: 'long_fund',
            asset: asset,
            side: PositionSide.long,
            margin: 100.0,
            leverage: 10,
            openedQuarter: 1,
          )
          .position;
      final shortPos = futuresEngine
          .openPosition(
            id: 'short_fund',
            asset: asset,
            side: PositionSide.short,
            margin: 100.0,
            leverage: 10,
            openedQuarter: 1,
          )
          .position;

      // Safe flat quarter (no wick touches 905 or 1095).
      final calmAsset = sampleAsset(
        price: 1000.0,
        quarterLow: 960.0,
        quarterHigh: 1040.0,
      );

      final result = futuresEngine.processQuarter(
        positions: [longPos, shortPos],
        assetsById: {calmAsset.id: calmAsset},
      );

      expect(result.liquidatedPositions, isEmpty);
      expect(result.survivingPositions, hasLength(2));

      // Funding fee = 1.5% of 1000 notional = 15 EUR per position.
      expect(result.totalFundingFeesCharged, closeTo(30.0, 1e-9));

      final updatedLong =
          result.survivingPositions.firstWhere((p) => p.id == 'long_fund');
      final updatedShort =
          result.survivingPositions.firstWhere((p) => p.id == 'short_fund');

      // Margin drops from 100 -> 85.
      expect(updatedLong.margin, closeTo(85.0, 1e-9));
      expect(updatedLong.totalFundingPaid, closeTo(15.0, 1e-9));
      // Long liq moves UP: 1000 - (85 - 5) / 1 = 920.0 (was 905.0).
      expect(updatedLong.liquidationPrice, closeTo(920.0, 1e-9));

      // Short margin drops from 100 -> 85.
      expect(updatedShort.margin, closeTo(85.0, 1e-9));
      // Short liq moves DOWN: 1000 + (85 - 5) / 1 = 1080.0 (was 1095.0).
      expect(updatedShort.liquidationPrice, closeTo(1080.0, 1e-9));
    });
  });

  group('GameController - Q4 Tax, Inflation, Win & Loss', () {
    List<Asset> flatAssets(List<Asset> current) {
      return current
          .map(
            (a) => a.copyWith(
              previousPrice: a.price,
              quarterLow: a.price,
              quarterHigh: a.price,
            ),
          )
          .toList();
    }

    test('applies Q4 +4% inflation and 15% capital gains tax on positive yearly realized profit', () {
      // Start at Year 1 Q4 with 2,000 EUR realized profit already booked this year.
      final controller = GameController(
        initialPlayer: const PlayerState(
          currentQuarter: 4,
          cash: 10000.0,
          quarterlySalary: 4500.0,
          essentialExpenses: 3000.0,
          yearlyRealizedProfit: 2000.0,
        ),
        enableRandomEvents: false,
      );

      controller.nextQuarter(customNextAssets: flatAssets(controller.assets));

      // Cash: 10000 + 4500 (salary) - 3000 (expenses) - 300 (15% of 2000) = 11200.
      expect(controller.player.cash, closeTo(11200.0, 1e-9));
      expect(controller.player.totalTaxPaid, closeTo(300.0, 1e-9));
      expect(controller.player.yearlyRealizedProfit, closeTo(0.0, 1e-9));

      // Essential expenses inflated by +4%: 3000 * 1.04 = 3120.
      expect(controller.player.essentialExpenses, closeTo(3120.0, 1e-9));
      expect(controller.player.currentQuarter, 5);
      expect(controller.player.currentYear, 2);
      expect(controller.player.quarterInYear, 1);
      expect(controller.player.lastQuarterSummary?.taxPaid, closeTo(300.0, 1e-9));
      expect(controller.player.lastQuarterSummary?.inflationApplied, isTrue);
    });

    test('does not charge tax in Q4 when yearly realized profit is negative or zero', () {
      final controller = GameController(
        initialPlayer: const PlayerState(
          currentQuarter: 4,
          cash: 5000.0,
          quarterlySalary: 4500.0,
          essentialExpenses: 3000.0,
          yearlyRealizedProfit: -1500.0,
        ),
        enableRandomEvents: false,
      );

      controller.nextQuarter(customNextAssets: flatAssets(controller.assets));

      // Cash: 5000 + 4500 - 3000 - 0 tax = 6500.
      expect(controller.player.cash, closeTo(6500.0, 1e-9));
      expect(controller.player.totalTaxPaid, closeTo(0.0, 1e-9));
      expect(controller.player.yearlyRealizedProfit, closeTo(0.0, 1e-9));
      expect(controller.player.essentialExpenses, closeTo(3120.0, 1e-9));
    });

    test('does not apply tax or inflation during Q1-Q3', () {
      final controller = GameController(
        initialPlayer: const PlayerState(
          currentQuarter: 1,
          cash: 5000.0,
          quarterlySalary: 4500.0,
          essentialExpenses: 3000.0,
          yearlyRealizedProfit: 1000.0,
        ),
        enableRandomEvents: false,
      );

      controller.nextQuarter(customNextAssets: flatAssets(controller.assets));

      expect(controller.player.cash, closeTo(6500.0, 1e-9));
      expect(controller.player.essentialExpenses, closeTo(3000.0, 1e-9));
      expect(controller.player.yearlyRealizedProfit, closeTo(1000.0, 1e-9));
      expect(controller.player.totalTaxPaid, closeTo(0.0, 1e-9));
      expect(controller.player.currentQuarter, 2);
    });

    test('triggers victory when quarterly passive income reaches or exceeds essential expenses', () {
      // NT Nuomos fondas: price 1000 EUR, quarterlyYield 1.8% => 18 EUR per unit per quarter.
      // Holding 170 units generates 3,060 EUR passive income >= 3,000 EUR expenses.
      final controller = GameController(
        initialPlayer: const PlayerState(
          currentQuarter: 5,
          cash: 5000.0,
          quarterlySalary: 4500.0,
          essentialExpenses: 3000.0,
          holdings: {
            'reit_fund': SpotHolding(
              assetId: 'reit_fund',
              quantity: 170.0,
              averageBuyPrice: 1000.0,
            ),
          },
        ),
        enableRandomEvents: false,
      );

      expect(controller.quarterlyPassiveIncome, closeTo(3060.0, 1e-9));
      controller.nextQuarter(customNextAssets: flatAssets(controller.assets));

      expect(controller.player.status, GameStatus.won);
      expect(controller.player.gameOverReason, GameOverReason.financialFreedom);
      expect(controller.player.isGameOver, isTrue);
    });

    test('triggers defeat when reaching end of quarter 40 without financial freedom', () {
      final controller = GameController(
        initialPlayer: const PlayerState(
          currentQuarter: 40,
          cash: 5000.0,
          quarterlySalary: 4500.0,
          essentialExpenses: 3000.0,
        ),
        enableRandomEvents: false,
      );

      controller.nextQuarter(customNextAssets: flatAssets(controller.assets));

      expect(controller.player.status, GameStatus.lost);
      expect(controller.player.gameOverReason, GameOverReason.timeExpired);
    });

    test('triggers bankruptcy defeat on unrecoverable negative balance', () {
      final controller = GameController(
        initialPlayer: const PlayerState(
          currentQuarter: 1,
          cash: -2000.0,
          quarterlySalary: 1000.0,
          essentialExpenses: 3000.0,
        ),
        enableRandomEvents: false,
      );

      controller.nextQuarter(customNextAssets: flatAssets(controller.assets));

      expect(controller.player.cash, lessThan(0));
      expect(controller.player.status, GameStatus.lost);
      expect(controller.player.gameOverReason, GameOverReason.bankruptcy);
    });

    test('spot sell records realized profit which is taxed 15% in Q4', () {
      final controller = GameController(
        initialPlayer: const PlayerState(
          currentQuarter: 4,
          cash: 5000.0,
          quarterlySalary: 4500.0,
          essentialExpenses: 3000.0,
          holdings: {
            'sp500_etf': SpotHolding(
              assetId: 'sp500_etf',
              quantity: 10.0,
              averageBuyPrice: 300.0, // Current price is 400 => +1000 profit
            ),
          },
        ),
        enableRandomEvents: false,
      );

      final err = controller.sellSpotAll(assetId: 'sp500_etf');
      expect(err, isNull);
      expect(controller.player.yearlyRealizedProfit, closeTo(1000.0, 1e-9));
      // Cash after selling 10 units @ 400 = 5000 + 4000 = 9000.
      expect(controller.player.cash, closeTo(9000.0, 1e-9));

      controller.nextQuarter(customNextAssets: flatAssets(controller.assets));
      // Cash: 9000 + 4500 - 3000 - 150 (15% of 1000) = 10350.
      expect(controller.player.cash, closeTo(10350.0, 1e-9));
      expect(controller.player.totalTaxPaid, closeTo(150.0, 1e-9));
    });
  });

  group('Phase 2 - Price History, Loans, Macro & Life Events', () {
    List<Asset> flatAssets(List<Asset> current) {
      return current
          .map(
            (a) => a.copyWith(
              previousPrice: a.price,
              quarterLow: a.price,
              quarterHigh: a.price,
            ),
          )
          .toList();
    }

    test('events deck contains at least 16 cards (8 Macro + 8 Life)', () {
      final macros = createMacroEvents();
      final lifes = createLifeEvents();
      expect(macros.length, greaterThanOrEqualTo(8));
      expect(lifes.length, greaterThanOrEqualTo(8));
      expect(macros.every((e) => e.type == EventType.macro), isTrue);
      expect(lifes.every((e) => e.type == EventType.life), isTrue);
      expect(lifes.where((e) => e.isChoiceCard).length, greaterThanOrEqualTo(2));
    });

    test('priceHistory records initial price and appends closing prices after each quarter', () {
      final controller = GameController(
        marketEngine: MarketEngine(random: Random(7)),
        enableRandomEvents: false,
      );

      final initialSpy = controller.assetById('sp500_etf')!;
      expect(initialSpy.priceHistory, [400.0]);

      controller.nextQuarter();
      final afterQ1 = controller.assetById('sp500_etf')!;
      expect(afterQ1.priceHistory, hasLength(2));
      expect(afterQ1.priceHistory.first, 400.0);
      expect(afterQ1.priceHistory.last, closeTo(afterQ1.price, 1e-9));

      controller.nextQuarter();
      final afterQ2 = controller.assetById('sp500_etf')!;
      expect(afterQ2.priceHistory, hasLength(3));
      expect(afterQ2.priceHistory[0], 400.0);
      expect(afterQ2.priceHistory[1], closeTo(afterQ1.price, 1e-9));
      expect(afterQ2.priceHistory[2], closeTo(afterQ2.price, 1e-9));
    });

    test('loan interest is deducted quarterly and increases total expenses (delays victory)', () {
      // REIT holds 170 units @ 1000 EUR, 1.8% yield => 3,060 EUR passive income.
      // Base essential expenses = 3,000 EUR (would normally win!).
      // Borrowing 10,000 EUR investment loan @ 6% APR => 10000 * 0.06 / 4 = 150 EUR quarterly interest.
      // Total expenses become 3,150 EUR > 3,060 EUR passive income => victory is delayed!
      final controller = GameController(
        initialPlayer: const PlayerState(
          currentQuarter: 1,
          cash: 5000.0,
          quarterlySalary: 4500.0,
          essentialExpenses: 3000.0,
          holdings: {
            'reit_fund': SpotHolding(
              assetId: 'reit_fund',
              quantity: 170.0,
              averageBuyPrice: 1000.0,
            ),
          },
        ),
        enableRandomEvents: false,
      );

      final borrowErr = controller.borrowLoan(
        type: LoanType.investment,
        amount: 10000.0,
      );
      expect(borrowErr, isNull);
      expect(controller.player.cash, closeTo(15000.0, 1e-9));
      expect(controller.quarterlyLoanInterest, closeTo(150.0, 1e-9));
      expect(controller.totalQuarterlyExpenses, closeTo(3150.0, 1e-9));

      controller.nextQuarter(customNextAssets: flatAssets(controller.assets));

      // Should NOT have won because 3,060 < 3,150!
      expect(controller.player.status, GameStatus.playing);
      // Cash: 15000 + 4500 (salary) + 3060 (passive) - 3000 (expenses) - 150 (interest) = 19410.
      expect(controller.player.cash, closeTo(19410.0, 1e-9));
      expect(controller.player.lastQuarterSummary?.loanPaymentsPaid,
          closeTo(150.0, 1e-9));

      // Repay full loan without penalty -> retirement threshold drops back to 3,000 EUR -> wins next quarter!
      final repayErr = controller.repayLoan(
        type: LoanType.investment,
        amount: 10000.0,
      );
      expect(repayErr, isNull);
      expect(controller.player.totalLoanDebt, closeTo(0.0, 1e-9));
      expect(controller.totalQuarterlyExpenses, closeTo(3000.0, 1e-9));

      controller.nextQuarter(customNextAssets: flatAssets(controller.assets));
      expect(controller.player.status, GameStatus.won);
      expect(controller.player.gameOverReason, GameOverReason.financialFreedom);
    });

    test('emergency rescue loan covers negative cash up to 10,000 EUR and triggers bankruptcy once exhausted', () {
      final controller = GameController(
        initialPlayer: const PlayerState(
          currentQuarter: 1,
          cash: 500.0,
          quarterlySalary: 1000.0,
          essentialExpenses: 3000.0,
        ),
        enableRandomEvents: false,
        autoEmergencyLoan: true,
      );

      // Quarter 1 cashflow: 500 + 1000 - 3000 = -1500 -> rescue loan borrows 1500 @ 18% APR.
      controller.nextQuarter(customNextAssets: flatAssets(controller.assets));
      expect(controller.player.status, GameStatus.playing);
      expect(controller.player.cash, closeTo(0.0, 1e-9));
      expect(controller.player.emergencyLoanBalance, closeTo(1500.0, 1e-9));

      // Now max out the 10,000 EUR emergency limit with zero assets and force negative cash.
      final bankruptController = GameController(
        initialPlayer: PlayerState(
          currentQuarter: 2,
          cash: 0.0,
          quarterlySalary: 1000.0,
          essentialExpenses: 3000.0,
          loans: const [
            Loan(
              id: 'loan_emergency',
              type: LoanType.emergency,
              title: 'Greitoji / gelbėjimosi paskola',
              principal: 10000.0,
              annualInterestRate: 0.18,
              maxLimit: 10000.0,
            ),
          ],
        ),
        enableRandomEvents: false,
        autoEmergencyLoan: true,
      );

      bankruptController.nextQuarter(
        customNextAssets: flatAssets(bankruptController.assets),
      );
      expect(bankruptController.player.status, GameStatus.lost);
      expect(bankruptController.player.gameOverReason, GameOverReason.bankruptcy);
    });

    test('macro card changes asset price and investment loan interest rate', () {
      final controller = GameController(enableRandomEvents: false);
      controller.borrowLoan(type: LoanType.investment, amount: 10000.0);
      expect(controller.player.investmentLoanAnnualRate, closeTo(0.06, 1e-9));

      // Trigger "Centrinis bankas kelia palūkanas": +2% loan rate, -5% S&P 500 ETF.
      final cbHike = createMacroEvents()
          .firstWhere((e) => e.id == 'macro_cb_hike');

      controller.nextQuarter(
        customNextAssets: flatAssets(controller.assets),
        forcedMacroEvent: cbHike,
      );

      // Investment loan rate rose from 6% -> 8%.
      expect(controller.player.investmentLoanAnnualRate, closeTo(0.08, 1e-9));
      expect(controller.quarterlyLoanInterest, closeTo(200.0, 1e-9));
      // S&P 500 ETF dropped -5%: 400 * 0.95 = 380.
      expect(controller.assetById('sp500_etf')!.price, closeTo(380.0, 1e-9));

      // Trigger "Kripto ETF patvirtinimas": +25% BTC (50,000 -> 62,500).
      final cryptoEtf = createMacroEvents()
          .firstWhere((e) => e.id == 'macro_crypto_etf');

      controller.nextQuarter(
        customNextAssets: flatAssets(controller.assets),
        forcedMacroEvent: cryptoEtf,
      );
      expect(controller.assetById('btc')!.price, closeTo(62500.0, 1e-9));
    });

    test('choice life event locks nextQuarter until resolved and updates cash and salary', () {
      final controller = GameController(enableRandomEvents: false);
      final trainingCard = createLifeEvents()
          .firstWhere((e) => e.id == 'life_pro_training');

      controller.nextQuarter(
        customNextAssets: flatAssets(controller.assets),
        forcedLifeEvent: trainingCard,
      );

      // Quarter advanced to 2 and life card is pending.
      expect(controller.player.currentQuarter, 2);
      expect(controller.player.hasPendingLifeEvent, isTrue);
      expect(controller.player.pendingLifeEvent?.id, 'life_pro_training');

      // Attempting nextQuarter while life event is pending must be ignored (locked).
      controller.nextQuarter(customNextAssets: flatAssets(controller.assets));
      expect(controller.player.currentQuarter, 2);

      final cashBeforeChoice = controller.player.cash; // 5000 + 4500 - 3000 = 6500
      final salaryBeforeChoice = controller.player.quarterlySalary; // 4500

      // Choose "Apmokėti mokymus (-1 200 €, +300 € ketv. atlyginimui, -10% energijos)".
      final err = controller.resolveLifeEvent(choiceId: 'pay_training');
      expect(err, isNull);
      expect(controller.player.hasPendingLifeEvent, isFalse);
      expect(controller.player.cash, closeTo(cashBeforeChoice - 1200.0, 1e-9));
      expect(
        controller.player.quarterlySalary,
        closeTo(salaryBeforeChoice + 300.0, 1e-9),
      );
      expect(controller.player.energy, 90);

      // Now nextQuarter is unlocked and advances to quarter 3.
      controller.nextQuarter(customNextAssets: flatAssets(controller.assets));
      expect(controller.player.currentQuarter, 3);
    });
  });

  group('Phase 3 - Player Actions, Burnout & Save/Load', () {
    List<Asset> flatAssets(List<Asset> current) {
      return current
          .map(
            (a) => a.copyWith(
              previousPrice: a.price,
              quarterLow: a.price,
              quarterHigh: a.price,
            ),
          )
          .toList();
    }

    test('player actions consume action points, update stats, and reset to 3 after nextQuarter', () {
      final controller = GameController(enableRandomEvents: false);
      expect(controller.player.actionPoints, 3);
      expect(controller.player.cash, 5000.0);
      expect(controller.player.energy, 100);
      expect(controller.player.quarterlySalary, 4500.0);

      // 1. Freelance: +1000 EUR, -20% energy, AP 3 -> 2.
      expect(controller.performPlayerAction(PlayerActionType.freelance), isNull);
      expect(controller.player.actionPoints, 2);
      expect(controller.player.cash, closeTo(6000.0, 1e-9));
      expect(controller.player.energy, 80);

      // 2. Upskill: -1000 EUR, -15% energy, +350 salary, AP 2 -> 1.
      expect(controller.performPlayerAction(PlayerActionType.upskill), isNull);
      expect(controller.player.actionPoints, 1);
      expect(controller.player.cash, closeTo(5000.0, 1e-9));
      expect(controller.player.energy, 65);
      expect(controller.player.quarterlySalary, closeTo(4850.0, 1e-9));

      // 3. Vacation: -400 EUR, +35% energy (65 + 35 = 100), AP 1 -> 0.
      expect(controller.performPlayerAction(PlayerActionType.vacation), isNull);
      expect(controller.player.actionPoints, 0);
      expect(controller.player.cash, closeTo(4600.0, 1e-9));
      expect(controller.player.energy, 100);

      // 4. No AP left -> rejected.
      expect(
        controller.performPlayerAction(PlayerActionType.weekendRest),
        isNotNull,
      );

      // Next quarter with healthy energy (>= 20%) restores action points to 3.
      controller.nextQuarter(customNextAssets: flatAssets(controller.assets));
      expect(controller.player.actionPoints, 3);
      expect(controller.player.isBurnedOut, isFalse);
    });

    test('rejects paid player action when cash is insufficient and clamps energy to 0..100', () {
      final controller = GameController(
        initialPlayer: const PlayerState(
          cash: 200.0,
          energy: 10,
        ),
        enableRandomEvents: false,
      );

      // Upskill costs 1000 EUR > 200 EUR cash -> rejected.
      expect(controller.performPlayerAction(PlayerActionType.upskill), isNotNull);
      // Freelance drops 10 - 20 -> clamped to 0.
      expect(controller.performPlayerAction(PlayerActionType.freelance), isNull);
      expect(controller.player.energy, 0);
    });

    test('burnout penalty grants only 1 action point when entering nextQuarter with energy < 20%', () {
      final controller = GameController(
        initialPlayer: const PlayerState(
          currentQuarter: 1,
          energy: 15,
          actionPoints: 3,
        ),
        enableRandomEvents: false,
      );

      expect(controller.player.isBurnoutRisk, isTrue);

      controller.nextQuarter(customNextAssets: flatAssets(controller.assets));
      expect(controller.player.currentQuarter, 2);
      expect(controller.player.actionPoints, 1);
      expect(controller.player.isBurnedOut, isTrue);
      expect(controller.player.lastQuarterSummary?.burnoutTriggered, isTrue);

      // Use the single action point to rest (+15% => 30% energy >= 20%).
      expect(
        controller.performPlayerAction(PlayerActionType.weekendRest),
        isNull,
      );
      expect(controller.player.energy, 30);
      expect(controller.player.actionPoints, 0);

      // Next quarter should recover from burnout and grant all 3 AP again.
      controller.nextQuarter(customNextAssets: flatAssets(controller.assets));
      expect(controller.player.actionPoints, 3);
      expect(controller.player.isBurnedOut, isFalse);
    });

    test('toJson / fromJson and StorageService preserve cash, quarter, priceHistory, futures, and loans', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      const storage = StorageService();

      final controller = GameController(
        marketEngine: MarketEngine(random: Random(99)),
        storageService: storage,
        enableRandomEvents: false,
      );

      // Mutate state richly: borrow loan, buy spot, open futures, advance 2 quarters with macro event.
      expect(
        controller.borrowLoan(type: LoanType.investment, amount: 8000.0),
        isNull,
      );
      expect(
        controller.buySpotByAmount(assetId: 'sp500_etf', amountEur: 2000.0),
        isNull,
      );
      expect(
        controller.openFuturesPosition(
          assetId: 'reit_fund',
          side: PositionSide.long,
          margin: 1000.0,
          leverage: 3,
        ),
        isNull,
      );

      final macro = createMacroEvents().first;
      controller.nextQuarter(
        overridePhase: MarketPhase.bear,
        forcedMacroEvent: macro,
      );
      controller.nextQuarter(overridePhase: MarketPhase.sideways);

      await controller.saveGame();

      // Verify direct JSON round-trip and SharedPreferences load into a fresh controller.
      final restored = GameController(storageService: storage);
      final didLoad = await restored.loadSavedGame();
      expect(didLoad, isTrue);

      expect(restored.player.currentQuarter, controller.player.currentQuarter);
      expect(restored.player.cash, closeTo(controller.player.cash, 1e-9));
      expect(restored.marketPhase, MarketPhase.sideways);
      expect(restored.player.loans, hasLength(1));
      expect(
        restored.player.loans.first.principal,
        closeTo(8000.0, 1e-9),
      );
      expect(restored.player.futuresPositions, hasLength(1));
      expect(
        restored.player.futuresPositions.first.id,
        controller.player.futuresPositions.first.id,
      );
      expect(
        restored.player.futuresPositions.first.liquidationPrice,
        closeTo(controller.player.futuresPositions.first.liquidationPrice, 1e-9),
      );
      expect(
        restored.assetById('sp500_etf')!.priceHistory,
        controller.assetById('sp500_etf')!.priceHistory,
      );
      expect(restored.assetById('sp500_etf')!.priceHistory.length, 3);
      expect(restored.player.quantityOf('sp500_etf'),
          closeTo(controller.player.quantityOf('sp500_etf'), 1e-9));

      // Verify resetGame clears persisted storage and resets state.
      await restored.resetGame();
      expect(restored.player.currentQuarter, 1);
      expect(restored.player.cash, 5000.0);
      expect(await storage.loadGame(), isNull);
    });
  });

  group('Phase 4 - Custom Profile, City Properties & Snapshot', () {
    test('startNewGameWithProfile sets quarterly salary = monthly * 3, expenses = monthly * 3, and saves profile', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      const storage = StorageService();
      final controller = GameController(storageService: storage);

      const customProfile = PlayerProfile(
        playerName: 'Tomas',
        monthlySalary: 2400.0,
        monthlyExpenses: 1350.0,
        startingCash: 9500.0,
        avatarStyle: AvatarStyle.emerald,
      );

      await controller.startNewGameWithProfile(customProfile);

      expect(controller.player.profile.playerName, 'Tomas');
      expect(controller.player.profile.avatarStyle, AvatarStyle.emerald);
      expect(controller.player.quarterlySalary, closeTo(7200.0, 1e-9));
      expect(controller.player.essentialExpenses, closeTo(4050.0, 1e-9));
      expect(controller.player.cash, closeTo(9500.0, 1e-9));
      expect(controller.player.lastCityLocationId, 'home');

      // Walk to the Bank and confirm snapshot restores profile & city position.
      controller.updateCityLocation('bank');
      await controller.saveGame();

      final restored = GameController(storageService: storage);
      expect(await restored.loadSavedGame(), isTrue);
      expect(restored.player.profile.playerName, 'Tomas');
      expect(restored.player.profile.avatarStyle, AvatarStyle.emerald);
      expect(restored.player.profile.monthlySalary, closeTo(2400.0, 1e-9));
      expect(restored.player.profile.monthlyExpenses, closeTo(1350.0, 1e-9));
      expect(restored.player.lastCityLocationId, 'bank');
    });

    test('city properties apply 20% discount in Crisis and add passive income toward retirement', () {
      final controller = GameController(
        initialPlayer: const PlayerState(
          cash: 25000.0,
          essentialExpenses: 400.0,
        ),
        enableRandomEvents: false,
      );

      final apt = controller.propertyById('prop_rental_apt')!;
      expect(controller.propertyPurchasePrice(apt), closeTo(18000.0, 1e-9));

      // Switch to Crisis -> 20% discount (18,000 * 0.80 = 14,400).
      controller.marketEngine.setPhase(MarketPhase.crisis);
      expect(controller.propertyPurchasePrice(apt), closeTo(14400.0, 1e-9));

      final buyErr = controller.buyCityProperty(apt.id);
      expect(buyErr, isNull);
      expect(controller.player.ownsProperty(apt.id), isTrue);
      expect(controller.player.cash, closeTo(10600.0, 1e-9));
      expect(controller.quarterlyPropertyIncome, closeTo(480.0, 1e-9));
      expect(controller.quarterlyPassiveIncome, closeTo(480.0, 1e-9));
    });
  });

  group('Phase 5 - Board Game, Dice Roll, AI Opponents & Save/Load', () {
    test('rollDice moves player around 16-tile loop (% 16) and applies rest/tax tile effects', () {
      final controller = GameController(
        initialPlayer: const PlayerState(
          cash: 5000.0,
          energy: 70,
          boardPosition: 0,
        ),
        enableRandomEvents: false,
      );

      expect(controller.boardTiles, hasLength(16));

      // Roll 6 from 0 -> lands on tile 6 (Futures / Svertas), no quarter pass.
      final res1 = controller.rollDice(forcedDiceValue: 6, forcedAiRolls: [3, 4]);
      expect(res1, isNotNull);
      expect(res1!.diceValue, 6);
      expect(res1.newPosition, 6);
      expect(res1.passedStart, isFalse);
      expect(controller.player.boardPosition, 6);
      expect(controller.player.lastDiceRoll, 6);
      expect(controller.player.currentQuarter, 1);

      // Roll 2 from 6 -> lands on tile 8 (Poilsis / Energija: +15% energy free).
      final res2 = controller.rollDice(forcedDiceValue: 2, forcedAiRolls: [2, 2]);
      expect(res2!.newPosition, 8);
      expect(res2.landedTile.type, BoardTileType.restEnergy);
      expect(controller.player.energy, 85);

      // Roll 6 from 8 -> tile 14, then roll 1 -> tile 15 (Mokesčiai: min(300, 5% of 5000 = 250) = 250).
      controller.rollDice(forcedDiceValue: 6, forcedAiRolls: [1, 1]);
      final resTax = controller.rollDice(forcedDiceValue: 1, forcedAiRolls: [1, 1]);
      expect(resTax!.newPosition, 15);
      expect(resTax.landedTile.type, BoardTileType.taxesExpenses);
      expect(controller.player.cash, closeTo(4750.0, 1e-9));
    });

    test('crossing or landing on tile 0 (STARTAS / ALGA) triggers nextQuarter automatically', () {
      final controller = GameController(
        initialPlayer: const PlayerState(
          currentQuarter: 1,
          cash: 5000.0,
          quarterlySalary: 4500.0,
          essentialExpenses: 3000.0,
          boardPosition: 14,
        ),
        enableRandomEvents: false,
      );

      // From tile 14, rolling 5 wraps (14 + 5) % 16 = 3 and crosses START (0) => triggers nextQuarter!
      final result = controller.rollDice(forcedDiceValue: 5, forcedAiRolls: [2, 3]);
      expect(result, isNotNull);
      expect(result!.passedStart, isTrue);
      expect(result.newPosition, 3);
      expect(controller.player.boardPosition, 3);
      expect(controller.player.currentQuarter, 2);
      // Salary (+4500) - Expenses (-3000) added to 5000 = 6500.
      expect(controller.player.cash, closeTo(6500.0, 1e-9));
    });

    test('2 AI opponents move around the board, grow passive income, and persist via StorageService', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      const storage = StorageService();

      final controller = GameController(
        storageService: storage,
        marketEngine: MarketEngine(random: Random(5)),
        random: Random(5),
        enableRandomEvents: false,
      );

      expect(controller.player.aiOpponents, hasLength(2));
      expect(controller.player.aiOpponents[0].name, 'Saulius (Kripto)');
      expect(controller.player.aiOpponents[1].name, 'Algirdas (ETF)');

      // Roll 3 times so both AI opponents move and cross START (0) to grow passive income.
      controller.rollDice(forcedDiceValue: 4, forcedAiRolls: [6, 6]);
      expect(controller.player.aiOpponents[0].boardPosition, 6);
      expect(controller.player.aiOpponents[1].boardPosition, 6);

      controller.rollDice(forcedDiceValue: 4, forcedAiRolls: [6, 6]);
      expect(controller.player.aiOpponents[0].boardPosition, 12);
      expect(controller.player.aiOpponents[1].boardPosition, 12);

      controller.rollDice(forcedDiceValue: 3, forcedAiRolls: [5, 5]);
      // (12 + 5) % 16 = 1 => both crossed START and completed quarter 1!
      expect(controller.player.aiOpponents[0].boardPosition, 1);
      expect(controller.player.aiOpponents[1].boardPosition, 1);
      expect(controller.player.aiOpponents[0].completedQuarters, 1);
      expect(controller.player.aiOpponents[1].completedQuarters, 1);
      expect(controller.player.aiOpponents[1].passiveIncome, greaterThan(0.0));

      await controller.saveGame();

      // Reload into fresh controller and verify boardPosition, lastDiceRoll, and AI rivals.
      final restored = GameController(storageService: storage);
      expect(await restored.loadSavedGame(), isTrue);
      expect(restored.player.boardPosition, controller.player.boardPosition);
      expect(restored.player.lastDiceRoll, 3);
      expect(restored.player.aiOpponents, hasLength(2));
      expect(restored.player.aiOpponents[0].boardPosition, 1);
      expect(
        restored.player.aiOpponents[1].passiveIncome,
        closeTo(controller.player.aiOpponents[1].passiveIncome, 1e-9),
      );
    });
  });

  group('Phase 6 - Sequential AI Turns & Balanced 40-Quarter Scaling', () {
    test('rollDice with advanceAiImmediately:false defers AI until advanceSingleAiOpponent is called sequentially', () {
      final controller = GameController(
        marketEngine: MarketEngine(random: Random(11)),
        random: Random(11),
        enableRandomEvents: false,
      );

      final res = controller.rollDice(
        forcedDiceValue: 4,
        advanceAiImmediately: false,
      );
      expect(res, isNotNull);
      expect(controller.player.boardPosition, 4);
      // Both AI rivals have not moved yet.
      expect(controller.player.aiOpponents[0].boardPosition, 0);
      expect(controller.player.aiOpponents[1].boardPosition, 0);

      // Move Saulius first (index 0).
      final ai0 = controller.advanceSingleAiOpponent(0, forcedRoll: 5);
      expect(ai0, isNotNull);
      expect(controller.player.aiOpponents[0].boardPosition, 5);
      expect(controller.player.aiOpponents[1].boardPosition, 0);

      // Move Algirdas second (index 1).
      final ai1 = controller.advanceSingleAiOpponent(1, forcedRoll: 3);
      expect(ai1, isNotNull);
      expect(controller.player.aiOpponents[0].boardPosition, 5);
      expect(controller.player.aiOpponents[1].boardPosition, 3);
    });

    test('AI passive income growth stays balanced across 5 early quarters and scales with expenses target', () {
      final controller = GameController(
        initialPlayer: PlayerState(
          essentialExpenses: 6000.0,
          aiOpponents: createInitialAiOpponents(targetExpenses: 6000.0),
        ),
        marketEngine: MarketEngine(random: Random(42), initialPhase: MarketPhase.bull),
        random: Random(42),
        enableRandomEvents: false,
      );

      // Simulate 5 full quarters (each 3 rolls of 6 = 18 >= 16 => 1 lap) for both AI rivals.
      for (var q = 0; q < 5; q++) {
        for (var r = 0; r < 3; r++) {
          controller.advanceSingleAiOpponent(0, forcedRoll: 6);
          controller.advanceSingleAiOpponent(1, forcedRoll: 6);
        }
      }

      final saulius = controller.player.aiOpponents[0];
      final algirdas = controller.player.aiOpponents[1];

      // Neither AI rival should have escaped to retirement in only 5 quarters,
      // yet both should show meaningful progress (> 10% of 6,000 EUR target).
      expect(saulius.hasRetired, isFalse);
      expect(algirdas.hasRetired, isFalse);
      expect(algirdas.passiveIncome, greaterThan(600.0));
      expect(algirdas.passiveIncome, lessThan(3000.0));
    });
  });
}
