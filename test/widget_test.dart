import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iseik_i_pensija/engine/engine.dart';
import 'package:iseik_i_pensija/models/models.dart';
import 'package:iseik_i_pensija/ui/app_theme.dart';
import 'package:iseik_i_pensija/ui/board_game_screen.dart';
import 'package:iseik_i_pensija/ui/city_game_screen.dart';
import 'package:iseik_i_pensija/ui/dashboard_screen.dart';
import 'package:iseik_i_pensija/ui/setup_screen.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    'DashboardScreen renders ActionsCard, Bank/Loans, fl_chart modal, Macro/Life events, and reset dialog',
    (WidgetTester tester) async {
      // Narrow Android viewport first (360x800).
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final controller = GameController(
        marketEngine: MarketEngine(random: Random(12)),
        enableRandomEvents: true,
        autoEmergencyLoan: true,
        random: Random(12),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: DashboardScreen(controller: controller),
        ),
      );

      expect(find.text('Išeik į pensiją per 10 metų'), findsOneWidget);
      expect(find.textContaining('Metai 1 • Q1'), findsOneWidget);
      expect(find.text('Veiksmai šiame ketvirtyje: 3 / 3'), findsOneWidget);
      expect(find.text('Papildomas darbas (Freelance)'), findsOneWidget);
      expect(find.text('Bankas / Paskolos'), findsOneWidget);

      // Perform a player action and confirm action points decrement 3 -> 2.
      await tester.tap(find.text('Papildomas darbas (Freelance)'));
      await tester.pumpAndSettle();
      expect(find.text('Veiksmai šiame ketvirtyje: 2 / 3'), findsOneWidget);

      // Scroll to S&P 500 ETF and open the fl_chart LineChart modal.
      await tester.ensureVisible(find.text('S&P 500 ETF'));
      await tester.tap(find.text('S&P 500 ETF'));
      await tester.pumpAndSettle();
      expect(find.byType(LineChart), findsOneWidget);
      await tester.tap(find.text('Uždaryti'));
      await tester.pumpAndSettle();

      // Advance quarter -> Macro news appears and Life Event AlertDialog opens.
      await tester.tap(find.textContaining('Kitas ketvirtis'));
      await tester.pumpAndSettle();

      expect(find.text('GYVENIMO ĮVYKIS'), findsOneWidget);
      expect(controller.player.hasPendingLifeEvent, isTrue);

      // Resolve the Life Event via the first button inside the AlertDialog.
      final dialogButton = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(FilledButton),
      );
      await tester.tap(dialogButton.first);
      await tester.pumpAndSettle();

      expect(controller.player.hasPendingLifeEvent, isFalse);
      expect(find.text('Šio ketvirčio naujiena'), findsOneWidget);
      expect(find.textContaining('Metai 1 • Q2'), findsOneWidget);

      // Test New Game confirmation AlertDialog.
      await tester.tap(find.byTooltip('Naujas žaidimas'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Ar tikrai norite pradėti iš naujo?'),
        findsOneWidget,
      );
      await tester.tap(find.text('Atšaukti'));
      await tester.pumpAndSettle();

      // Verify wide Windows desktop viewport (1280x800) with zero layout errors.
      tester.view.physicalSize = const Size(1280, 800);
      await tester.pumpAndSettle();
      expect(find.text('Bankas / Paskolos'), findsOneWidget);
    },
  );

  testWidgets('HUD displays Perdegimo rizika when energy is below 20%',
      (WidgetTester tester) async {
    final controller = GameController(
      initialPlayer: const PlayerState(
        energy: 15,
        isBurnedOut: true,
        actionPoints: 1,
      ),
      enableRandomEvents: false,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: DashboardScreen(controller: controller),
      ),
    );

    expect(find.text('Perdegimo rizika'), findsOneWidget);
    expect(find.text('15%'), findsOneWidget);
    expect(find.textContaining('Perdegimas!'), findsOneWidget);
  });

  testWidgets('SetupScreen creates custom profile and CityGameScreen renders on mobile & desktop',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    PlayerProfile? submitted;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: SetupScreen(
          onStartGame: (profile) => submitted = profile,
        ),
      ),
    );

    expect(find.text('Susikurk savo finansinį profilį'), findsOneWidget);
    expect(find.text('PRADĖTI GYVENIMĄ MIESTE'), findsOneWidget);

    await tester.ensureVisible(find.text('PRADĖTI GYVENIMĄ MIESTE'));
    await tester.tap(find.text('PRADĖTI GYVENIMĄ MIESTE'));
    await tester.pumpAndSettle();

    expect(submitted, isNotNull);
    expect(submitted!.quarterlySalary, closeTo(4500.0, 1e-9));
    expect(submitted!.quarterlyExpenses, closeTo(3000.0, 1e-9));

    final controller = GameController(enableRandomEvents: false);
    await controller.startNewGameWithProfile(submitted!);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: CityGameScreen(
          controller: controller,
          onStartNewGameSetup: () {},
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Tavo Butas'), findsOneWidget);
    expect(find.text('Biuras'), findsOneWidget);
    expect(find.text('Akademija'), findsOneWidget);
    expect(find.text('Bankas'), findsOneWidget);
    expect(find.text('Išmanusis telefonas / Birža'), findsOneWidget);
    expect(find.text('Kitas sezonas (Ketvirtis)'), findsOneWidget);

    // Also verify narrow Android viewport renders without layout overflow.
    tester.view.physicalSize = const Size(360, 800);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Išmanusis telefonas / Birža'), findsOneWidget);
  });

  testWidgets('BoardGameScreen renders 16-tile board, dice, 3 tabs, and AI rivals on mobile & desktop',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final controller = GameController(
      marketEngine: MarketEngine(random: Random(10)),
      random: Random(10),
      enableRandomEvents: false,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: BoardGameScreen(
          controller: controller,
          onStartNewGameSetup: () {},
        ),
      ),
    );

    expect(find.text('RIDENTI KAULIUKĄ'), findsOneWidget);
    expect(find.text('Lenta'), findsOneWidget);
    expect(find.text('Portfelis & Birža'), findsOneWidget);
    expect(find.text('Veiksmai & Varžovai'), findsOneWidget);

    // Switch to Tab 3 (Veiksmai & Varžovai) and confirm AI opponents & ActionsCard render.
    await tester.tap(find.text('Veiksmai & Varžovai'));
    await tester.pumpAndSettle();
    expect(find.text('Saulius (Kripto)'), findsOneWidget);
    expect(find.text('Algirdas (ETF)'), findsOneWidget);
    expect(find.text('Papildomas darbas (Freelance)'), findsOneWidget);

    // Switch to Tab 2 (Portfelis & Birža) and confirm full trading dashboard renders.
    await tester.tap(find.text('Portfelis & Birža'));
    await tester.pumpAndSettle();
    expect(find.text('S&P 500 ETF'), findsOneWidget);

    // Switch back to Tab 1 (Lenta) on wide Windows desktop viewport (1280x800).
    tester.view.physicalSize = const Size(1280, 800);
    await tester.tap(find.text('Lenta'));
    await tester.pumpAndSettle();
    expect(find.text('STARTAS / ALGA'), findsOneWidget);
    expect(find.text('RIDENTI KAULIUKĄ'), findsOneWidget);
  });
}
