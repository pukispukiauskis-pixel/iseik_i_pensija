import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:iseik_i_pensija/engine/engine.dart';
import 'package:iseik_i_pensija/models/models.dart';
import 'package:iseik_i_pensija/ui/app_theme.dart';
import 'package:iseik_i_pensija/ui/game_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('TradingEngine - Leverage, PnL, Liquidation, Victory & Records', () {
    test('calculates LONG PnL accurately with 1x and 20x leverage', () {
      // 1x LONG: 1,000 € at 50,000 $ -> 55,000 $ (+10%) => +100 € PnL.
      final engine1x = TradingEngine(
        random: Random(1),
        initialBalance: 1000.0,
        initialPrice: 50000.0,
      );
      engine1x.selectLeverage(1);
      expect(engine1x.openPosition(PositionSide.long), isTrue);

      engine1x.applyPriceTick(55000.0);
      expect(engine1x.state.unrealizedPnl, closeTo(100.0, 1e-9));
      expect(engine1x.state.unrealizedRoiPercent, closeTo(10.0, 1e-9));

      final closed1x = engine1x.closePosition();
      expect(closed1x, closeTo(100.0, 1e-9));
      expect(engine1x.state.balance, closeTo(1100.0, 1e-9));
      expect(engine1x.state.hasOpenPosition, isFalse);

      // 20x LONG: 1,000 € at 50,000 $ -> 51,000 $ (+2%) => +400 € PnL (+40% ROI).
      final engine20x = TradingEngine(
        random: Random(2),
        initialBalance: 1000.0,
        initialPrice: 50000.0,
      );
      engine20x.selectLeverage(20);
      expect(engine20x.openPosition(PositionSide.long), isTrue);
      // Leverage cannot be changed while a position is open.
      engine20x.selectLeverage(50);
      expect(engine20x.state.selectedLeverage, 20);

      engine20x.applyPriceTick(51000.0);
      expect(engine20x.state.unrealizedPnl, closeTo(400.0, 1e-9));
      expect(engine20x.state.unrealizedRoiPercent, closeTo(40.0, 1e-9));

      engine20x.closePosition();
      expect(engine20x.state.balance, closeTo(1400.0, 1e-9));
    });

    test('calculates SHORT PnL accurately on price drops and rises', () {
      final engine = TradingEngine(
        random: Random(3),
        initialBalance: 1000.0,
        initialPrice: 50000.0,
      );
      engine.selectLeverage(20);
      expect(engine.openPosition(PositionSide.short), isTrue);

      // Price drops -2% (50,000 -> 49,000) => 20x SHORT earns +40% = +400 €.
      engine.applyPriceTick(49000.0);
      expect(engine.state.unrealizedPnl, closeTo(400.0, 1e-9));

      // Price rises +1% above entry (50,500) => 20x SHORT loses -20% = -200 €.
      engine.applyPriceTick(50500.0);
      expect(engine.state.unrealizedPnl, closeTo(-200.0, 1e-9));

      engine.closePosition();
      expect(engine.state.balance, closeTo(800.0, 1e-9));
    });

    test('triggers instant LIQUIDATION when unrealized loss reaches -100%', () {
      // 20x LONG at 50,000 $ => liquidation price = 47,500 $ (-5% drop).
      final longEngine = TradingEngine(
        random: Random(4),
        initialBalance: 1000.0,
        initialPrice: 50000.0,
      );
      longEngine.selectLeverage(20);
      longEngine.openPosition(PositionSide.long);
      expect(longEngine.state.openPosition!.liquidationPrice, closeTo(47500.0, 1e-9));

      longEngine.applyPriceTick(47500.0);
      expect(longEngine.state.phase, GamePhase.liquidated);
      expect(longEngine.state.balance, closeTo(0.0, 1e-9));
      expect(longEngine.state.hasOpenPosition, isFalse);

      // 50x SHORT at 50,000 $ => liquidation price = 51,000 $ (+2% rise).
      final shortEngine = TradingEngine(
        random: Random(5),
        initialBalance: 1000.0,
        initialPrice: 50000.0,
      );
      shortEngine.selectLeverage(50);
      shortEngine.openPosition(PositionSide.short);
      expect(shortEngine.state.openPosition!.liquidationPrice, closeTo(51000.0, 1e-9));

      shortEngine.applyPriceTick(51000.0);
      expect(shortEngine.state.phase, GamePhase.liquidated);
      expect(shortEngine.state.balance, closeTo(0.0, 1e-9));
    });

    test('triggers MILLIONAIRE victory at >= 1,000,000 EUR and persists bestBalance', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      const storage = RecordStorage();

      final engine = TradingEngine(
        random: Random(6),
        recordStorage: storage,
        initialBalance: 500000.0,
        initialPrice: 50000.0,
      );

      engine.selectLeverage(20);
      engine.openPosition(PositionSide.long);

      // +5% move at 20x leverage = +100% gain => 500,000 -> 1,000,000 €!
      engine.applyPriceTick(52500.0);

      expect(engine.state.phase, GamePhase.won);
      expect(engine.state.balance, greaterThanOrEqualTo(1000000.0));
      expect(engine.state.bestBalance, greaterThanOrEqualTo(1000000.0));
      expect(engine.state.newRecordAchieved, isTrue);

      // Confirm RecordStorage persisted bestBalance for future sessions.
      await engine.flushRecord();
      final freshEngine = TradingEngine(
        random: Random(7),
        recordStorage: storage,
      );
      await freshEngine.loadRecord();
      expect(freshEngine.state.bestBalance, greaterThanOrEqualTo(1000000.0));
    });

    test('dynamic market events activate and countdown timer expires cleanly at 00:00', () {
      final engine = TradingEngine(random: Random(8));
      engine.triggerMarketEvent(MarketEventType.whaleBuy);
      expect(engine.state.activeEvent?.headlineLt, 'BANGINIS PERKA! 🚀');

      // Step through entire 180 seconds in 0.1s ticks.
      for (var i = 0; i < 1850; i++) {
        engine.step(0.1);
        if (engine.state.isGameOver) break;
      }

      expect(engine.state.remainingSeconds, closeTo(0.0, 1e-9));
      expect(engine.state.phase, GamePhase.timeUp);
    });
  });

  group('GameScreen Widget Tests', () {
    testWidgets(
      'GameScreen renders cleanly on Android 360px and Windows 1280px, opens & closes trades',
      (WidgetTester tester) async {
        // Test narrow Android viewport (360x800).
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
            home: GameScreen(engine: engine, autoStartTicker: false),
          ),
        );

        expect(find.text('KRIPTO BANGA'), findsOneWidget);
        expect(find.text('LONG (KILS ▲)'), findsOneWidget);
        expect(find.text('SHORT (KRIS ▼)'), findsOneWidget);
        expect(find.text('03:00'), findsOneWidget);

        // Select 20x leverage and open LONG.
        await tester.tap(find.text('20x'));
        await tester.pump();
        expect(engine.state.selectedLeverage, 20);

        await tester.tap(find.text('LONG (KILS ▲)'));
        await tester.pump();
        expect(engine.state.hasOpenPosition, isTrue);
        expect(find.textContaining('UŽDARYTI SANDORĮ'), findsOneWidget);

        // Simulate price rise +2% -> +400 € PnL and close trade.
        engine.applyPriceTick(51000.0);
        await tester.pump();
        expect(find.textContaining('+400 €'), findsWidgets);

        await tester.tap(find.textContaining('UŽDARYTI SANDORĮ'));
        await tester.pump(const Duration(milliseconds: 1500));
        expect(engine.state.hasOpenPosition, isFalse);
        expect(engine.state.balance, closeTo(1400.0, 1e-9));

        // Switch to wide Windows desktop viewport (1280x800) with zero overflow.
        tester.view.physicalSize = const Size(1280, 800);
        await tester.pump();
        expect(find.text('LONG (KILS ▲)'), findsOneWidget);
        expect(find.text('SHORT (KRIS ▼)'), findsOneWidget);
      },
    );
  });
}
