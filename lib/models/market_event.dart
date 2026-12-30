/// Dynamic real-time market shock events triggered every 15–25 seconds.
enum MarketEventType {
  whaleBuy,
  exchangePanic,
  fedAnnouncement,
  etfApproved,
  fudNews,
}

/// Active news flash event modifying price drift and volatility for 5–8 seconds.
class MarketEvent {
  const MarketEvent({
    required this.type,
    required this.headlineLt,
    required this.driftPerSecond,
    required this.volatilityMultiplier,
    required this.totalDurationSeconds,
    required this.remainingSeconds,
    required this.accentColorHex,
  });

  final MarketEventType type;

  /// Lithuanian flashing headline displayed above the live chart.
  final String headlineLt;

  /// Directional drift bias per second (positive = pump, negative = dump).
  final double driftPerSecond;

  /// Multiplier applied to base price volatility during the event.
  final double volatilityMultiplier;

  final double totalDurationSeconds;
  final double remainingSeconds;
  final int accentColorHex;

  bool get isExpired => remainingSeconds <= 0.0;

  MarketEvent copyWith({double? remainingSeconds}) {
    return MarketEvent(
      type: type,
      headlineLt: headlineLt,
      driftPerSecond: driftPerSecond,
      volatilityMultiplier: volatilityMultiplier,
      totalDurationSeconds: totalDurationSeconds,
      remainingSeconds: remainingSeconds ?? this.remainingSeconds,
      accentColorHex: accentColorHex,
    );
  }
}
