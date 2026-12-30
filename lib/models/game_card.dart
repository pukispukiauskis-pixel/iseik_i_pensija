/// Visual and strategic archetype of a playable financial card.
enum CardCategory {
  income,
  leverage,
  hedge,
  special,
}

/// Represents a single card in the player's deck, hand, or Black Market shop.
class GameCard {
  const GameCard({
    required this.uid,
    required this.templateId,
    required this.name,
    required this.subtitle,
    required this.category,
    this.baseProfit = 0.0,
    this.multMultiplier = 1.0,
    this.profitPerCurrentRisk = 0.0,
    this.riskDelta = 0,
    this.shopCost = 4,
    this.isUpgraded = false,
    required this.accentColorHex,
  });

  /// Unique runtime instance identifier (allows multiple copies of the same card in deck).
  final String uid;

  /// Catalog template identifier (e.g., "dividend_check", "crypto_10x").
  final String templateId;

  /// Lithuanian card title shown on the card face.
  final String name;

  /// Concise Lithuanian effect text shown on the card face.
  final String subtitle;

  final CardCategory category;

  /// Flat base EUR profit added to the hand's Base € pool.
  final double baseProfit;

  /// Multiplicative factor applied to the hand's Mult x pool (1.0 = no change).
  final double multMultiplier;

  /// Additional Base € added per 1% of current risk when this card resolves (e.g., Short: +30 €/%).
  final double profitPerCurrentRisk;

  /// Risk percentage added (positive) or reduced (negative) when played.
  final int riskDelta;

  /// Cost in Black Market Tokens when offered in the shop.
  final int shopCost;

  /// Whether this card is an upgraded rare Black Market card.
  final bool isUpgraded;

  /// Neon highlight color hex for procedural card framing.
  final int accentColorHex;

  /// Returns true if playing this card increases risk (`riskDelta > 0`).
  bool get isRisky => riskDelta > 0;

  GameCard copyWith({
    String? uid,
    String? templateId,
    String? name,
    String? subtitle,
    CardCategory? category,
    double? baseProfit,
    double? multMultiplier,
    double? profitPerCurrentRisk,
    int? riskDelta,
    int? shopCost,
    bool? isUpgraded,
    int? accentColorHex,
  }) {
    return GameCard(
      uid: uid ?? this.uid,
      templateId: templateId ?? this.templateId,
      name: name ?? this.name,
      subtitle: subtitle ?? this.subtitle,
      category: category ?? this.category,
      baseProfit: baseProfit ?? this.baseProfit,
      multMultiplier: multMultiplier ?? this.multMultiplier,
      profitPerCurrentRisk: profitPerCurrentRisk ?? this.profitPerCurrentRisk,
      riskDelta: riskDelta ?? this.riskDelta,
      shopCost: shopCost ?? this.shopCost,
      isUpgraded: isUpgraded ?? this.isUpgraded,
      accentColorHex: accentColorHex ?? this.accentColorHex,
    );
  }
}
