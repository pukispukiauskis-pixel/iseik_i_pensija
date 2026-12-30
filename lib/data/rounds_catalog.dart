import '../models/round_config.dart';

/// 9-round campaign progression culminating in the Juodoji Gulbė (Black Swan) Boss.
class RoundsCatalog {
  const RoundsCatalog._();

  static const List<RoundConfig> rounds = <RoundConfig>[
    RoundConfig(roundNumber: 1, targetProfit: 2500.0),
    RoundConfig(roundNumber: 2, targetProfit: 4500.0),
    RoundConfig(
      roundNumber: 3,
      targetProfit: 7500.0,
      bossRule: BossRule.hyperinflation,
      bossTitle: 'BOSAS: Hiperinfliacija',
      bossDescription: 'Visų kortų Bazinis pelnas (Base €) sumažintas 30%.',
    ),
    RoundConfig(roundNumber: 4, targetProfit: 12000.0),
    RoundConfig(roundNumber: 5, targetProfit: 20000.0),
    RoundConfig(
      roundNumber: 6,
      targetProfit: 32000.0,
      bossRule: BossRule.secAudit,
      bossTitle: 'BOSAS: SEC Auditas',
      bossDescription:
          'Jei vienu ėjimu sužaidi >1 kortą su rizika, Daugiklis (Mult) sumažėja perpus.',
    ),
    RoundConfig(roundNumber: 7, targetProfit: 50000.0),
    RoundConfig(roundNumber: 8, targetProfit: 80000.0),
    RoundConfig(
      roundNumber: 9,
      targetProfit: 125000.0,
      bossRule: BossRule.blackSwan,
      bossTitle: 'BOSAS: Juodoji Gulbė',
      bossDescription:
          'Kiekvieno ėjimo pradžioje rizika automatiškai pakyla +15%.',
    ),
  ];

  static RoundConfig forRound(int roundNumber) {
    final idx = (roundNumber - 1).clamp(0, rounds.length - 1);
    return rounds[idx];
  }
}
