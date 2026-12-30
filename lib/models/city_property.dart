/// Represents a purchasable Real Estate or Business building located on the 2D city map.
class CityProperty {
  const CityProperty({
    required this.id,
    required this.name,
    required this.description,
    required this.basePrice,
    required this.quarterlyPassiveIncome,
    required this.kind,
  });

  final String id;

  /// Lithuanian name displayed on the city map and modal.
  final String name;

  /// Lithuanian description explaining the passive income source.
  final String description;

  /// Baseline purchase price in EUR (discounted during MarketPhase.crisis).
  final double basePrice;

  /// Guaranteed passive cashflow generated each quarter in EUR.
  final double quarterlyPassiveIncome;

  /// Visual silhouette type used by the procedural city building painter.
  final CityPropertyKind kind;

  /// Annualized yield percent based on [basePrice].
  double get annualYieldPercent =>
      basePrice > 0 ? ((quarterlyPassiveIncome * 4.0) / basePrice) * 100.0 : 0.0;
}

/// Visual building archetypes for purchasable city properties.
enum CityPropertyKind {
  rentalApartment,
  cafe,
  solarPlant,
  officeTower,
}
