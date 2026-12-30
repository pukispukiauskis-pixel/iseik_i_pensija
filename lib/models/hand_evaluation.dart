/// Detailed breakdown returned by evaluating a 1–3 card combo left-to-right.
class HandEvaluation {
  const HandEvaluation({
    required this.baseProfit,
    required this.multiplier,
    required this.finalProfit,
    required this.startingRisk,
    required this.resultingRisk,
    required this.marginCallTriggered,
    required this.parachuteSaved,
    required this.secAuditPenaltyApplied,
    required this.hyperinflationApplied,
    required this.riskyCardsPlayed,
  });

  static const HandEvaluation empty = HandEvaluation(
    baseProfit: 0.0,
    multiplier: 1.0,
    finalProfit: 0.0,
    startingRisk: 0,
    resultingRisk: 0,
    marginCallTriggered: false,
    parachuteSaved: false,
    secAuditPenaltyApplied: false,
    hyperinflationApplied: false,
    riskyCardsPlayed: 0,
  );

  final double baseProfit;
  final double multiplier;
  final double finalProfit;
  final int startingRisk;
  final int resultingRisk;
  final bool marginCallTriggered;
  final bool parachuteSaved;
  final bool secAuditPenaltyApplied;
  final bool hyperinflationApplied;
  final int riskyCardsPlayed;
}
