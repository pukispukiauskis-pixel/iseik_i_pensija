/// Passive artifacts (Relics) purchasable in the Black Market shop (up to 4 active).
enum RelicType {
  algoBot,
  goldenParachute,
  cryptoWhale,
  coolMind,
}

/// Immutable specification for a passive financial roguelite relic.
class Relic {
  const Relic({
    required this.type,
    required this.name,
    required this.description,
    required this.cost,
    required this.accentColorHex,
  });

  final RelicType type;

  /// Lithuanian name displayed in the HUD and shop.
  final String name;

  /// Lithuanian passive effect description.
  final String description;

  /// Price in Black Market Tokens.
  final int cost;

  /// Neon accent hex color.
  final int accentColorHex;
}
