/// Represents the macroeconomic market regime for a given quarter.
enum MarketPhase {
  bull,
  sideways,
  bear,
  crisis;

  /// Lithuanian display label shown in the UI.
  String get displayNameLt {
    switch (this) {
      case MarketPhase.bull:
        return 'Bulių rinka';
      case MarketPhase.sideways:
        return 'Šoninis judėjimas';
      case MarketPhase.bear:
        return 'Meškų rinka';
      case MarketPhase.crisis:
        return 'Krizė';
    }
  }

  String toJson() => name;

  static MarketPhase fromJson(String? value) {
    return MarketPhase.values.firstWhere(
      (phase) => phase.name == value,
      orElse: () => MarketPhase.bull,
    );
  }
}
