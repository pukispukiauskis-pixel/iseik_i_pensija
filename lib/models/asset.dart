/// Broad asset classes available for investment in the game.
enum AssetClass {
  equityEtf,
  crypto,
  governmentBond,
  realEstateFund;

  String toJson() => name;

  static AssetClass fromJson(String? value) {
    return AssetClass.values.firstWhere(
      (item) => item.name == value,
      orElse: () => AssetClass.equityEtf,
    );
  }
}

/// Represents a tradable financial instrument with quarterly price, history, and yield data.
class Asset {
  const Asset({
    required this.id,
    required this.name,
    required this.ticker,
    required this.assetClass,
    required this.price,
    required this.previousPrice,
    required this.quarterLow,
    required this.quarterHigh,
    required this.beta,
    required this.volatility,
    required this.quarterlyYield,
    required this.yieldLabel,
    this.priceHistory = const <double>[],
  });

  final String id;

  /// Lithuanian display name shown in the UI.
  final String name;

  final String ticker;
  final AssetClass assetClass;

  /// Current quarter closing price in EUR.
  final double price;

  /// Previous quarter closing price in EUR.
  final double previousPrice;

  /// Lowest intra-quarter spike (used to test Long futures liquidations).
  final double quarterLow;

  /// Highest intra-quarter spike (used to test Short futures liquidations).
  final double quarterHigh;

  /// Sensitivity to broader market phase movements.
  final double beta;

  /// Quarterly idiosyncratic volatility (standard deviation).
  final double volatility;

  /// Quarterly passive yield rate as a decimal (e.g., 0.01 = 1.0%).
  final double quarterlyYield;

  /// Lithuanian label describing the yield type (e.g., "Dividendai").
  final String yieldLabel;

  /// Historical closing prices starting with the initial price and appending each quarter.
  final List<double> priceHistory;

  /// Guaranteed non-empty price series for chart rendering.
  List<double> get effectivePriceHistory =>
      priceHistory.isEmpty ? <double>[price] : priceHistory;

  /// Initial starting price of this asset.
  double get initialPrice =>
      priceHistory.isEmpty ? price : priceHistory.first;

  /// Percentage price change compared to the previous quarter.
  double get priceChangePercent {
    if (previousPrice <= 0) return 0.0;
    return ((price - previousPrice) / previousPrice) * 100.0;
  }

  /// Cumulative percentage price change since game start.
  double get totalReturnPercent {
    final start = initialPrice;
    if (start <= 0) return 0.0;
    return ((price - start) / start) * 100.0;
  }

  Asset copyWith({
    String? id,
    String? name,
    String? ticker,
    AssetClass? assetClass,
    double? price,
    double? previousPrice,
    double? quarterLow,
    double? quarterHigh,
    double? beta,
    double? volatility,
    double? quarterlyYield,
    String? yieldLabel,
    List<double>? priceHistory,
  }) {
    return Asset(
      id: id ?? this.id,
      name: name ?? this.name,
      ticker: ticker ?? this.ticker,
      assetClass: assetClass ?? this.assetClass,
      price: price ?? this.price,
      previousPrice: previousPrice ?? this.previousPrice,
      quarterLow: quarterLow ?? this.quarterLow,
      quarterHigh: quarterHigh ?? this.quarterHigh,
      beta: beta ?? this.beta,
      volatility: volatility ?? this.volatility,
      quarterlyYield: quarterlyYield ?? this.quarterlyYield,
      yieldLabel: yieldLabel ?? this.yieldLabel,
      priceHistory: priceHistory ?? this.priceHistory,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'name': name,
      'ticker': ticker,
      'assetClass': assetClass.toJson(),
      'price': price,
      'previousPrice': previousPrice,
      'quarterLow': quarterLow,
      'quarterHigh': quarterHigh,
      'beta': beta,
      'volatility': volatility,
      'quarterlyYield': quarterlyYield,
      'yieldLabel': yieldLabel,
      'priceHistory': effectivePriceHistory,
    };
  }

  factory Asset.fromJson(Map<String, dynamic> json) {
    final price = (json['price'] as num).toDouble();
    final rawHistory = json['priceHistory'] as List<dynamic>?;
    final history = rawHistory != null
        ? List<double>.unmodifiable(
            rawHistory.map((item) => (item as num).toDouble()),
          )
        : <double>[price];

    return Asset(
      id: json['id'] as String,
      name: json['name'] as String,
      ticker: json['ticker'] as String,
      assetClass: AssetClass.fromJson(json['assetClass'] as String?),
      price: price,
      previousPrice: (json['previousPrice'] as num).toDouble(),
      quarterLow: (json['quarterLow'] as num).toDouble(),
      quarterHigh: (json['quarterHigh'] as num).toDouble(),
      beta: (json['beta'] as num).toDouble(),
      volatility: (json['volatility'] as num).toDouble(),
      quarterlyYield: (json['quarterlyYield'] as num).toDouble(),
      yieldLabel: json['yieldLabel'] as String,
      priceHistory: history,
    );
  }
}
