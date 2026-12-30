import '../models/ai_opponent.dart';
import '../models/board_tile.dart';

/// Creates the balanced 16-tile square perimeter loop (5x5 grid outer ring, indices 0..15).
List<BoardTile> createBoardTiles() {
  return const <BoardTile>[
    // Top row: left -> right (indices 0..4)
    BoardTile(
      index: 0,
      type: BoardTileType.startSalary,
      title: 'STARTAS / ALGA',
      shortLabel: 'STARTAS',
      description:
          'Kirtus arba atsistojus čia, pasibaigia ketvirtis: gaunate atlyginimą, pasyvias pajamas, atnaujinama rinka ir infliacija.',
      accentColorHex: 0xFF22C55E,
      gridRow: 0,
      gridCol: 0,
    ),
    BoardTile(
      index: 1,
      type: BoardTileType.stocksEtf,
      title: 'Akcijos & ETF',
      shortLabel: 'ETF',
      description: 'Investuokite į S&P 500 ETF arba saugias Valstybės obligacijas.',
      accentColorHex: 0xFF38BDF8,
      gridRow: 0,
      gridCol: 1,
    ),
    BoardTile(
      index: 2,
      type: BoardTileType.lifeEvent,
      title: 'Gyvenimo įvykis',
      shortLabel: 'ĮVYKIS',
      description: 'Netikėtas gyvenimo posūkis – priimkite finansinį sprendimą!',
      accentColorHex: 0xFFA855F7,
      gridRow: 0,
      gridCol: 2,
    ),
    BoardTile(
      index: 3,
      type: BoardTileType.cryptoExchange,
      title: 'Kripto birža',
      shortLabel: 'KRIPTO',
      description: 'Greita prekyba Bitcoin / BTC su staking grąža ir dideliu kintamumu.',
      accentColorHex: 0xFFF59E0B,
      gridRow: 0,
      gridCol: 3,
    ),
    BoardTile(
      index: 4,
      type: BoardTileType.realEstateBusiness,
      title: 'NT / Verslas',
      shortLabel: 'NT / VERSL.',
      description:
          'Įsigykite pasyvių pajamų pastatą arba NT fondą. Krizės metu – -20% nuolaida!',
      accentColorHex: 0xFF14B8A6,
      gridRow: 0,
      gridCol: 4,
    ),

    // Right column: top -> bottom (indices 5..8)
    BoardTile(
      index: 5,
      type: BoardTileType.marketNews,
      title: 'Rinkos naujiena',
      shortLabel: 'NAUJIENA',
      description: 'Sužinokite naujausią makroekonominę rinkos fazę ir kainų kryptį.',
      accentColorHex: 0xFF60A5FA,
      gridRow: 1,
      gridCol: 4,
    ),
    BoardTile(
      index: 6,
      type: BoardTileType.futuresLeverage,
      title: 'Futures / Svertas',
      shortLabel: 'FUTURES',
      description: 'Atidarykite Long arba Short svertinę poziciją (2x–10x) biržoje.',
      accentColorHex: 0xFFE879F9,
      gridRow: 2,
      gridCol: 4,
    ),
    BoardTile(
      index: 7,
      type: BoardTileType.taxesExpenses,
      title: 'Mokesčiai / Išlaidos',
      shortLabel: 'MOKESČIAI',
      description: 'Netikėtos išlaidos: nuskaičiuojama 300 € arba 5% grynųjų (kas mažiau).',
      accentColorHex: 0xFFEF4444,
      gridRow: 3,
      gridCol: 4,
    ),
    BoardTile(
      index: 8,
      type: BoardTileType.restEnergy,
      title: 'Poilsis / Energija',
      shortLabel: 'POILSIS',
      description: 'Nemokamas poilsis po įtemptos savaitės: +15% energijos!',
      accentColorHex: 0xFF10B981,
      gridRow: 4,
      gridCol: 4,
    ),

    // Bottom row: right -> left (indices 9..12)
    BoardTile(
      index: 9,
      type: BoardTileType.stocksEtf,
      title: 'Akcijos & ETF',
      shortLabel: 'ETF',
      description: 'Papildykite S&P 500 ETF ar obligacijų portfelį dividendams.',
      accentColorHex: 0xFF38BDF8,
      gridRow: 4,
      gridCol: 3,
    ),
    BoardTile(
      index: 10,
      type: BoardTileType.bankLoans,
      title: 'Bankas / Paskolos',
      shortLabel: 'BANKAS',
      description: 'Pasiskolinkite investicijoms arba grąžinkite paskolą be baudų.',
      accentColorHex: 0xFFFBBF24,
      gridRow: 4,
      gridCol: 2,
    ),
    BoardTile(
      index: 11,
      type: BoardTileType.cryptoExchange,
      title: 'Kripto birža',
      shortLabel: 'KRIPTO',
      description: 'Pirkite arba parduokite Bitcoin / BTC dabartine rinkos kaina.',
      accentColorHex: 0xFFF59E0B,
      gridRow: 4,
      gridCol: 1,
    ),
    BoardTile(
      index: 12,
      type: BoardTileType.realEstateBusiness,
      title: 'NT / Verslas',
      shortLabel: 'NT / VERSL.',
      description:
          'Plėskite pasyvių pajamų nekilnojamojo turto ir verslo imperiją (-20% Krizėje).',
      accentColorHex: 0xFF14B8A6,
      gridRow: 4,
      gridCol: 0,
    ),

    // Left column: bottom -> top (indices 13..15)
    BoardTile(
      index: 13,
      type: BoardTileType.lifeEvent,
      title: 'Gyvenimo įvykis',
      shortLabel: 'ĮVYKIS',
      description: 'Ištraukiama gyvenimo įvykio kortelė – pasirinkite savo strategiją!',
      accentColorHex: 0xFFA855F7,
      gridRow: 3,
      gridCol: 0,
    ),
    BoardTile(
      index: 14,
      type: BoardTileType.futuresLeverage,
      title: 'Futures / Svertas',
      shortLabel: 'FUTURES',
      description: 'Svertinės Long / Short pozicijos su dinamine likvidacijos kaina.',
      accentColorHex: 0xFFE879F9,
      gridRow: 2,
      gridCol: 0,
    ),
    BoardTile(
      index: 15,
      type: BoardTileType.taxesExpenses,
      title: 'Mokesčiai / Išlaidos',
      shortLabel: 'MOKESČIAI',
      description: 'Papildomos išlaidos: nuskaičiuojama 300 € arba 5% grynųjų (kas mažiau).',
      accentColorHex: 0xFFEF4444,
      gridRow: 1,
      gridCol: 0,
    ),
  ];
}

/// Creates the 2 default AI competitors racing on the board.
List<AiOpponent> createInitialAiOpponents({double targetExpenses = 3000.0}) {
  return <AiOpponent>[
    AiOpponent(
      id: 'ai_saulius',
      name: 'Saulius (Kripto)',
      strategyLabel: 'Agresyvi kripto ir sverto strategija',
      tokenLetter: 'S',
      riskProfile: AiRiskProfile.cryptoAggressive,
      colorHex: 0xFFFB923C,
      boardPosition: 0,
      lastDiceRoll: 0,
      passiveIncome: 0.0,
      targetExpenses: targetExpenses,
      completedQuarters: 0,
    ),
    AiOpponent(
      id: 'ai_algirdas',
      name: 'Algirdas (ETF)',
      strategyLabel: 'Subalansuota dividendų ir ETF strategija',
      tokenLetter: 'A',
      riskProfile: AiRiskProfile.etfSteady,
      colorHex: 0xFFE879F9,
      boardPosition: 0,
      lastDiceRoll: 0,
      passiveIncome: 0.0,
      targetExpenses: targetExpenses,
      completedQuarters: 0,
    ),
  ];
}
