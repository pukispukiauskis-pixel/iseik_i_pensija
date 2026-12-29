/// Direction of a leveraged futures contract.
enum PositionSide {
  long,
  short;

  /// Lithuanian display label shown in the UI.
  String get displayNameLt {
    switch (this) {
      case PositionSide.long:
        return 'ILGA (Long)';
      case PositionSide.short:
        return 'TRUMPA (Short)';
    }
  }

  String toJson() => name;

  static PositionSide fromJson(String? value) {
    return PositionSide.values.firstWhere(
      (side) => side.name == value,
      orElse: () => PositionSide.long,
    );
  }
}

/// Represents an isolated-margin leveraged futures position.
class FuturesPosition {
  const FuturesPosition({
    required this.id,
    required this.assetId,
    required this.assetName,
    required this.side,
    required this.entryPrice,
    required this.quantity,
    required this.leverage,
    required this.initialMargin,
    required this.margin,
    required this.openFee,
    required this.totalFundingPaid,
    required this.maintenanceMarginRate,
    required this.liquidationPrice,
    required this.openedQuarter,
  });

  final String id;
  final String assetId;
  final String assetName;
  final PositionSide side;
  final double entryPrice;

  /// Underlying asset quantity controlled by the contract.
  final double quantity;

  /// Leverage multiplier (2x, 3x, 5x, or 10x).
  final int leverage;

  /// Initial isolated margin posted when opening the position.
  final double initialMargin;

  /// Current remaining isolated margin after quarterly funding deductions.
  final double margin;

  /// Trading fee paid when opening the position (0.06% of notional).
  final double openFee;

  /// Cumulative funding fees deducted from isolated margin.
  final double totalFundingPaid;

  /// Maintenance Margin Rate (default 0.5% = 0.005).
  final double maintenanceMarginRate;

  /// Dynamic liquidation price recalculated each quarter after funding fees.
  final double liquidationPrice;

  final int openedQuarter;

  /// Initial notional contract value in EUR.
  double get notionalValue => quantity * entryPrice;

  /// Minimum equity required to keep the position open.
  double get maintenanceMargin => notionalValue * maintenanceMarginRate;

  /// Unrealized price PnL at [currentPrice] before closing fees.
  double unrealizedPnl(double currentPrice) {
    switch (side) {
      case PositionSide.long:
        return quantity * (currentPrice - entryPrice);
      case PositionSide.short:
        return quantity * (entryPrice - currentPrice);
    }
  }

  /// Current isolated equity (remaining margin + unrealized PnL).
  double equity(double currentPrice) => margin + unrealizedPnl(currentPrice);

  /// Net PnL accounting for funding fees and opening fee.
  double netPnl(double currentPrice) =>
      equity(currentPrice) - initialMargin - openFee;

  /// Return on initial margin in percent based on unrealized PnL.
  double roiPercent(double currentPrice) {
    if (initialMargin <= 0) return 0.0;
    return (unrealizedPnl(currentPrice) / initialMargin) * 100.0;
  }

  FuturesPosition copyWith({
    String? id,
    String? assetId,
    String? assetName,
    PositionSide? side,
    double? entryPrice,
    double? quantity,
    int? leverage,
    double? initialMargin,
    double? margin,
    double? openFee,
    double? totalFundingPaid,
    double? maintenanceMarginRate,
    double? liquidationPrice,
    int? openedQuarter,
  }) {
    return FuturesPosition(
      id: id ?? this.id,
      assetId: assetId ?? this.assetId,
      assetName: assetName ?? this.assetName,
      side: side ?? this.side,
      entryPrice: entryPrice ?? this.entryPrice,
      quantity: quantity ?? this.quantity,
      leverage: leverage ?? this.leverage,
      initialMargin: initialMargin ?? this.initialMargin,
      margin: margin ?? this.margin,
      openFee: openFee ?? this.openFee,
      totalFundingPaid: totalFundingPaid ?? this.totalFundingPaid,
      maintenanceMarginRate:
          maintenanceMarginRate ?? this.maintenanceMarginRate,
      liquidationPrice: liquidationPrice ?? this.liquidationPrice,
      openedQuarter: openedQuarter ?? this.openedQuarter,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'assetId': assetId,
      'assetName': assetName,
      'side': side.toJson(),
      'entryPrice': entryPrice,
      'quantity': quantity,
      'leverage': leverage,
      'initialMargin': initialMargin,
      'margin': margin,
      'openFee': openFee,
      'totalFundingPaid': totalFundingPaid,
      'maintenanceMarginRate': maintenanceMarginRate,
      'liquidationPrice': liquidationPrice,
      'openedQuarter': openedQuarter,
    };
  }

  factory FuturesPosition.fromJson(Map<String, dynamic> json) {
    return FuturesPosition(
      id: json['id'] as String,
      assetId: json['assetId'] as String,
      assetName: json['assetName'] as String,
      side: PositionSide.fromJson(json['side'] as String?),
      entryPrice: (json['entryPrice'] as num).toDouble(),
      quantity: (json['quantity'] as num).toDouble(),
      leverage: (json['leverage'] as num).toInt(),
      initialMargin: (json['initialMargin'] as num).toDouble(),
      margin: (json['margin'] as num).toDouble(),
      openFee: (json['openFee'] as num).toDouble(),
      totalFundingPaid: (json['totalFundingPaid'] as num).toDouble(),
      maintenanceMarginRate: (json['maintenanceMarginRate'] as num).toDouble(),
      liquidationPrice: (json['liquidationPrice'] as num).toDouble(),
      openedQuarter: (json['openedQuarter'] as num).toInt(),
    );
  }
}
