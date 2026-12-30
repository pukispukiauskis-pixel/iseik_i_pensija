import '../models/game_card.dart';

/// Catalog of the 12 core financial roguelite card types plus upgraded Black Market cards.
class CardsCatalog {
  const CardsCatalog._();

  // --- 12 Core Starter Card Templates ---

  static GameCard dividendCheck(String uid) => GameCard(
        uid: uid,
        templateId: 'dividend_check',
        name: 'Dividendų čekis',
        subtitle: '+600 € | 0% rizikos',
        category: CardCategory.income,
        baseProfit: 600.0,
        riskDelta: 0,
        shopCost: 3,
        accentColorHex: 0xFF10B981,
      );

  static GameCard blueChips(String uid) => GameCard(
        uid: uid,
        templateId: 'blue_chips',
        name: 'Mėlynieji žetonai',
        subtitle: '+900 € | +5% rizikos',
        category: CardCategory.income,
        baseProfit: 900.0,
        riskDelta: 5,
        shopCost: 3,
        accentColorHex: 0xFF22D3EE,
      );

  static GameCard leverage5x(String uid) => GameCard(
        uid: uid,
        templateId: 'leverage_5x',
        name: '5x Svertas',
        subtitle: '×2.0 Mult | +25% rizikos',
        category: CardCategory.leverage,
        multMultiplier: 2.0,
        riskDelta: 25,
        shopCost: 4,
        accentColorHex: 0xFFFACC15,
      );

  static GameCard crypto10x(String uid) => GameCard(
        uid: uid,
        templateId: 'crypto_10x',
        name: '10x Kripto Svertas',
        subtitle: '×3.5 Mult | +45% rizikos',
        category: CardCategory.leverage,
        multMultiplier: 3.5,
        riskDelta: 45,
        shopCost: 5,
        accentColorHex: 0xFFF43F5E,
      );

  static GameCard shortPosition(String uid) => GameCard(
        uid: uid,
        templateId: 'short_position',
        name: 'Trumpa pozicija (Short)',
        subtitle: '+30 € už 1% rizikos | +10% riz.',
        category: CardCategory.special,
        profitPerCurrentRisk: 30.0,
        riskDelta: 10,
        shopCost: 4,
        accentColorHex: 0xFFA855F7,
      );

  static GameCard hedgePolicy(String uid) => GameCard(
        uid: uid,
        templateId: 'hedge_policy',
        name: 'Draudimo polisas (Hedge)',
        subtitle: '-30% rizikos | +200 €',
        category: CardCategory.hedge,
        baseProfit: 200.0,
        riskDelta: -30,
        shopCost: 3,
        accentColorHex: 0xFF38BDF8,
      );

  static GameCard insiderTip(String uid) => GameCard(
        uid: uid,
        templateId: 'insider_tip',
        name: 'Insaiderio žinutė',
        subtitle: '+1 200 € | +15% rizikos',
        category: CardCategory.income,
        baseProfit: 1200.0,
        riskDelta: 15,
        shopCost: 4,
        accentColorHex: 0xFFF59E0B,
      );

  static GameCard centralBankMoney(String uid) => GameCard(
        uid: uid,
        templateId: 'central_bank_money',
        name: 'Centrinio banko pinigai',
        subtitle: '×1.5 Mult | -15% rizikos',
        category: CardCategory.hedge,
        multMultiplier: 1.5,
        riskDelta: -15,
        shopCost: 4,
        accentColorHex: 0xFF22D3EE,
      );

  static GameCard rentalIncome(String uid) => GameCard(
        uid: uid,
        templateId: 'rental_income',
        name: 'Būsto nuoma',
        subtitle: '+750 € | 0% rizikos',
        category: CardCategory.income,
        baseProfit: 750.0,
        riskDelta: 0,
        shopCost: 3,
        accentColorHex: 0xFF10B981,
      );

  static GameCard fomoWave(String uid) => GameCard(
        uid: uid,
        templateId: 'fomo_wave',
        name: 'FOMO banga',
        subtitle: '×2.5 Mult | +35% rizikos',
        category: CardCategory.leverage,
        multMultiplier: 2.5,
        riskDelta: 35,
        shopCost: 4,
        accentColorHex: 0xFFFB7185,
      );

  static GameCard marketCorrection(String uid) => GameCard(
        uid: uid,
        templateId: 'market_correction',
        name: 'Rinkos korekcija',
        subtitle: '-40% rizikos | ×1.2 Mult',
        category: CardCategory.hedge,
        multMultiplier: 1.2,
        riskDelta: -40,
        shopCost: 4,
        accentColorHex: 0xFF38BDF8,
      );

  static GameCard startupExit(String uid) => GameCard(
        uid: uid,
        templateId: 'startup_exit',
        name: 'Startuolio išėjimas (Exit)',
        subtitle: '+2 000 € | +30% rizikos',
        category: CardCategory.special,
        baseProfit: 2000.0,
        riskDelta: 30,
        shopCost: 5,
        accentColorHex: 0xFFFACC15,
      );

  /// All 12 core card factory builders.
  static List<GameCard Function(String)> get coreCardBuilders => [
        dividendCheck,
        blueChips,
        leverage5x,
        crypto10x,
        shortPosition,
        hedgePolicy,
        insiderTip,
        centralBankMoney,
        rentalIncome,
        fomoWave,
        marketCorrection,
        startupExit,
      ];

  /// Builds the balanced 18-card starting deck containing every one of the 12 unique card types.
  static List<GameCard> createStartingDeck() {
    var seq = 1;
    String nextUid(String prefix) => '${prefix}_${seq++}';

    return <GameCard>[
      dividendCheck(nextUid('div')),
      dividendCheck(nextUid('div')),
      blueChips(nextUid('blue')),
      blueChips(nextUid('blue')),
      rentalIncome(nextUid('rent')),
      rentalIncome(nextUid('rent')),
      insiderTip(nextUid('ins')),
      startupExit(nextUid('exit')),
      leverage5x(nextUid('lev5')),
      leverage5x(nextUid('lev5')),
      crypto10x(nextUid('cry10')),
      fomoWave(nextUid('fomo')),
      shortPosition(nextUid('short')),
      hedgePolicy(nextUid('hedge')),
      hedgePolicy(nextUid('hedge')),
      centralBankMoney(nextUid('cb')),
      centralBankMoney(nextUid('cb')),
      marketCorrection(nextUid('corr')),
    ];
  }

  // --- Stronger Upgraded Cards Sold in the Black Market Shop ---

  static List<GameCard Function(String)> get blackMarketCardBuilders => [
        (uid) => GameCard(
              uid: uid,
              templateId: 'shop_mega_exit',
              name: 'Unicorn IPO (Exit+)',
              subtitle: '+4 500 € | +30% rizikos',
              category: CardCategory.special,
              baseProfit: 4500.0,
              riskDelta: 30,
              shopCost: 5,
              isUpgraded: true,
              accentColorHex: 0xFFFACC15,
            ),
        (uid) => GameCard(
              uid: uid,
              templateId: 'shop_defi_20x',
              name: '20x DeFi Svertas',
              subtitle: '×4.5 Mult | +45% rizikos',
              category: CardCategory.leverage,
              multMultiplier: 4.5,
              riskDelta: 45,
              shopCost: 5,
              isUpgraded: true,
              accentColorHex: 0xFFF43F5E,
            ),
        (uid) => GameCard(
              uid: uid,
              templateId: 'shop_fed_printer',
              name: 'Pinigų spausdinimas+',
              subtitle: '×2.2 Mult | -25% rizikos',
              category: CardCategory.hedge,
              multMultiplier: 2.2,
              riskDelta: -25,
              shopCost: 5,
              isUpgraded: true,
              accentColorHex: 0xFF22D3EE,
            ),
        (uid) => GameCard(
              uid: uid,
              templateId: 'shop_gold_hedge',
              name: 'Aukso rezervas (Hedge+)',
              subtitle: '-50% rizikos | +1 000 €',
              category: CardCategory.hedge,
              baseProfit: 1000.0,
              riskDelta: -50,
              shopCost: 4,
              isUpgraded: true,
              accentColorHex: 0xFF10B981,
            ),
        (uid) => GameCard(
              uid: uid,
              templateId: 'shop_quantum_short',
              name: 'Kvantinis Short+',
              subtitle: '+65 € už 1% rizikos | +15% riz.',
              category: CardCategory.special,
              profitPerCurrentRisk: 65.0,
              riskDelta: 15,
              shopCost: 5,
              isUpgraded: true,
              accentColorHex: 0xFFA855F7,
            ),
        (uid) => GameCard(
              uid: uid,
              templateId: 'shop_sovereign_fund',
              name: 'Suverenus fondas',
              subtitle: '+2 600 € | 0% rizikos',
              category: CardCategory.income,
              baseProfit: 2600.0,
              riskDelta: 0,
              shopCost: 4,
              isUpgraded: true,
              accentColorHex: 0xFF10B981,
            ),
      ];
}
