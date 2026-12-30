/// Special boss modifier active on rounds 3, 6, and 9.
enum BossRule {
  none,
  hyperinflation,
  secAudit,
  blackSwan,
}

/// Configuration for a single round (1–9) including profit target and optional boss rule.
class RoundConfig {
  const RoundConfig({
    required this.roundNumber,
    required this.targetProfit,
    this.bossRule = BossRule.none,
    this.bossTitle,
    this.bossDescription,
  });

  final int roundNumber;
  final double targetProfit;
  final BossRule bossRule;

  /// Lithuanian boss title (non-null for rounds 3, 6, 9).
  final String? bossTitle;

  /// Lithuanian boss mechanic explanation.
  final String? bossDescription;

  bool get isBoss => bossRule != BossRule.none;
}
