import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:iseik_i_pensija/engine/engine.dart';
import 'package:iseik_i_pensija/models/models.dart';
import 'package:iseik_i_pensija/ui/app_theme.dart';
import 'package:iseik_i_pensija/ui/game_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('TradingEngine - Leverage, Isolated Margin, Streaks & Speed', () {
    test('calculates LONG and SHORT PnL accurately with 1x and 20x leverage', () {
      // 1x LONG with 100% bet: 1,000 € at 50,000 $ -> 55,000 $ (+10%) => +100 € PnL.
      final engine1x = TradingEngine(
        random: Random(1),
        initialBalance: 1000.0,
        initialPrice: 50000.0,
      );
      engine1x.selectBetPercent(1.0);
      engine1x.selectLeverage(1);
      expect(engine1x.openPosition(PositionSide.long), isTrue);

      engine1x.applyPriceTick(55000.0);
      expect(engine1x.state.unrealizedPnl, closeTo(100.0, 1e-9));
      engine1x.closePosition();
      expect(engine1x.state.balance, closeTo(1100.0, 1e-9));

      // 20x SHORT with default 50% bet (margin = 500 €): 50,000 $ -> 49,000 $ (-2%) => +200 € PnL (+40% ROI).
      final engineShort = TradingEngine(
        random: Random(2),
        initialBalance: 1000.0,
        initialPrice: 50000.0,
      );
      expect(engineShort.state.betPercent, closeTo(0.50, 1e-9));
      engineShort.selectLeverage(20);
      expect(engineShort.openPosition(PositionSide.short), isTrue);
      expect(engineShort.state.openPosition!.margin, closeTo(500.0, 1e-9));

      engineShort.applyPriceTick(49000.0);
      expect(engineShort.state.unrealizedPnl, closeTo(200.0, 1e-9));
      expect(engineShort.state.unrealizedRoiPercent, closeTo(40.0, 1e-9));
      engineShort.closePosition();
      expect(engineShort.state.balance, closeTo(1200.0, 1e-9));
    });

    test('isolated liquidation with 25% bet loses only margin and continues with 75% balance', () {
      final engine = TradingEngine(
        random: Random(3),
        initialBalance: 1000.0,
        initialPrice: 50000.0,
      );
      engine.selectBetPercent(0.25); // 250 € isolated margin, 750 € safe balance
      engine.selectLeverage(20); // liquidation at -5% = 47,500 $
      expect(engine.openPosition(PositionSide.long), isTrue);
      expect(engine.state.openPosition!.margin, closeTo(250.0, 1e-9));
      expect(engine.state.safeBalance, closeTo(750.0, 1e-9));

      // Hit liquidation price -> only the 250 € margin is lost, game keeps playing!
      engine.applyPriceTick(47500.0);

      expect(engine.state.phase, GamePhase.playing);
      expect(engine.state.hasOpenPosition, isFalse);
      expect(engine.state.balance, closeTo(750.0, 1e-9));
      expect(engine.state.winStreak, 0);
      expect(engine.state.lastClosedWasLiquidated, isTrue);
      expect(engine.state.recentTrades.first.wasLiquidated, isTrue);
    });

    test('full game-over LIQUIDATION triggers when 100% balance is liquidated', () {
      final engine = TradingEngine(
        random: Random(4),
        initialBalance: 1000.0,
        initialPrice: 50000.0,
      );
      engine.selectBetPercent(1.0); // 100% all-in
      engine.selectLeverage(50); // SHORT liquidation at +2% = 51,000 $
      engine.openPosition(PositionSide.short);

      engine.applyPriceTick(51000.0);

      expect(engine.state.phase, GamePhase.liquidated);
      expect(engine.state.balance, closeTo(0.0, 1e-9));
      expect(engine.state.hasOpenPosition, isFalse);
    });

    test('winStreak grows, adds +10% bonus per streak level (max +50%), and resets on loss', () {
      final engine = TradingEngine(
        random: Random(5),
        initialBalance: 1000.0,
        initialPrice: 50000.0,
      );
      engine.selectBetPercent(1.0);
      engine.selectLeverage(1);

      // Win 1 (+10% move => +100 € raw, streak 1 => 0% bonus).
      engine.openPosition(PositionSide.long);
      engine.applyPriceTick(55000.0);
      final w1 = engine.closePosition()!;
      expect(w1.newWinStreak, 1);
      expect(w1.streakBonusEarned, closeTo(0.0, 1e-9));
      expect(w1.realizedPnl, closeTo(100.0, 1e-9));
      expect(engine.state.balance, closeTo(1100.0, 1e-9));

      // Win 2 (+10% move => +110 € raw, streak 2 => +10% bonus = +11 € => +121 € total).
      engine.openPosition(PositionSide.long);
      engine.applyPriceTick(60500.0);
      final w2 = engine.closePosition()!;
      expect(w2.newWinStreak, 2);
      expect(w2.streakBonusEarned, closeTo(11.0, 1e-9));
      expect(w2.realizedPnl, closeTo(121.0, 1e-9));

      // Win 3 (+10% move => streak 3 => +20% bonus!).
      final balBeforeW3 = engine.state.balance;
      engine.openPosition(PositionSide.long);
      engine.applyPriceTick(66550.0);
      final w3 = engine.closePosition()!;
      expect(w3.newWinStreak, 3);
      expect(w3.streakBonusEarned, closeTo(balBeforeW3 * 0.10 * 0.20, 1e-6));
      expect(engine.state.winStreak, 3);

      // Losing trade resets winStreak to 0.
      engine.openPosition(PositionSide.long);
      engine.applyPriceTick(60000.0);
      final loss = engine.closePosition()!;
      expect(loss.newWinStreak, 0);
      expect(engine.state.winStreak, 0);

      // Recent trades capped at 4 entries.
      expect(engine.state.recentTrades, hasLength(4));
    });

    test('MILLIONAIRE victory triggers at >= 1,000,000 EUR and persists bestBalance', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      const storage = RecordStorage();

      final engine = TradingEngine(
        random: Random(6),
        recordStorage: storage,
        initialBalance: 500000.0,
        initialPrice: 50000.0,
      );
      engine.selectBetPercent(1.0);
      engine.selectLeverage(20);
      engine.openPosition(PositionSide.long);

      engine.applyPriceTick(52500.0);
      expect(engine.state.phase, GamePhase.won);
      expect(engine.state.balance, greaterThanOrEqualTo(1000000.0));

      await engine.flushRecord();
      final fresh = TradingEngine(random: Random(7), recordStorage: storage);
      await fresh.loadRecord();
      expect(fresh.state.bestBalance, greaterThanOrEqualTo(1000000.0));
    });

    test('speedMultiplier switches 0.5x/1x/2x while EMA aligns with priceHistory and timer stays real-time', () {
      final engine = TradingEngine(random: Random(8));
      expect(engine.state.speedMultiplier, 1.0);
      expect(engine.state.emaHistory.length, engine.state.priceHistory.length);

      engine.selectSpeed(0.5);
      expect(engine.state.speedMultiplier, 0.5);
      engine.step(0.1);
      expect(engine.state.remainingSeconds, closeTo(179.9, 1e-6));

      engine.selectSpeed(2.0);
      expect(engine.state.speedMultiplier, 2.0);
      engine.step(0.1);
      expect(engine.state.remainingSeconds, closeTo(179.8, 1e-6));
      expect(engine.state.emaHistory.length, engine.state.priceHistory.length);
    });
  });

  group('GameScreen Widget Tests', () {
    testWidgets(
      'GameScreen toggles 0.5x/1x/2x speed, bet sizes 25%/50%/100%, shows streak 🔥, and fits Android & Windows',
      (WidgetTester tester) async {
        // Narrow Android viewport (360x800).
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final engine = TradingEngine(
          random: Random(10),
          initialBalance: 1000.0,
          initialPrice: 50000.0,
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.darkTheme,
            home: GameScreen(
              engine: engine,
              autoStartTicker: false,
              checkUpdatesOnStart: false,
            ),
          ),
        );

        // Speed selector [0.5x | 1x | 2x] works cleanly.
        expect(find.text('0.5x'), findsOneWidget);
        expect(find.text('2x'), findsOneWidget);
        await tester.tap(find.text('0.5x'));
        await tester.pump();
        expect(engine.state.speedMultiplier, 0.5);

        await tester.tap(find.text('2x'));
        await tester.pump();
        expect(engine.state.speedMultiplier, 2.0);

        // Bet size selector [25% | 50% | 100%] works cleanly.
        await tester.tap(find.text('25%'));
        await tester.pump();
        expect(engine.state.betPercent, 0.25);

        // Win 2 consecutive trades to display 🔥 x2 streak badge!
        await tester.tap(find.text('LONG (KILS ▲)'));
        await tester.pump();
        engine.applyPriceTick(51000.0);
        await tester.pump();
        await tester.tap(find.textContaining('UŽDARYTI SANDORĮ'));
        await tester.pump(const Duration(milliseconds: 1300));

        await tester.tap(find.text('LONG (KILS ▲)'));
        await tester.pump();
        engine.applyPriceTick(52000.0);
        await tester.pump();
        await tester.tap(find.textContaining('UŽDARYTI SANDORĮ'));
        await tester.pump(const Duration(milliseconds: 1300));

        expect(engine.state.winStreak, 2);
        expect(find.text('🔥 x2'), findsOneWidget);

        // Wide Windows desktop viewport (1280x800) with zero overflow.
        tester.view.physicalSize = const Size(1280, 800);
        await tester.pump();
        expect(find.text('LONG (KILS ▲)'), findsOneWidget);
        expect(find.text('SHORT (KRIS ▼)'), findsOneWidget);
      },
    );
  });
}
