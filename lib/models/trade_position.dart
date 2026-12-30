import 'dart:math';

/// Direction of an active leveraged arcade trade.
enum PositionSide {
  long,
  short;

  /// Lithuanian display label shown in the UI.
  String get displayNameLt {
    switch (this) {
      case PositionSide.long:
        return 'LONG (KILS ▲)';
      case PositionSide.short:
        return 'SHORT (KRIS ▼)';
    }
  }
}

/// Represents a single active isolated-margin leveraged position.
class TradePosition {
  const TradePosition({
    required this.side,
    required this.entryPrice,
    required this.margin,
    required this.leverage,
    required this.betPercent,
  });

  final PositionSide side;

  /// Underlying asset price in USD at the moment the position was opened.
  final double entryPrice;

  /// Isolated margin staked on this position in EUR (`balance * betPercent`).
  final double margin;

  /// Selected leverage multiplier (1x, 5x, 20x, 50x).
  final int leverage;

  /// Fraction of balance allocated to this trade (0.25, 0.50, or 1.0).
  final double betPercent;

  /// Exact price where unrealized loss reaches -100% of [margin] (`margin + pnl == 0`).
  double get liquidationPrice {
    if (leverage <= 0) return 0.0;
    final ratio = 1.0 / leverage;
    switch (side) {
      case PositionSide.long:
        return max(0.0, entryPrice * (1.0 - ratio));
      case PositionSide.short:
        return entryPrice * (1.0 + ratio);
    }
  }

  /// Unrealized PnL in EUR at [currentPrice].
  ///
  /// LONG:  `margin * leverage * ((currentPrice - entryPrice) / entryPrice)`
  /// SHORT: `margin * leverage * ((entryPrice - currentPrice) / entryPrice)`
  double pnl(double currentPrice) {
    if (entryPrice <= 0) return 0.0;
    final priceChangeRatio = switch (side) {
      PositionSide.long => (currentPrice - entryPrice) / entryPrice,
      PositionSide.short => (entryPrice - currentPrice) / entryPrice,
    };
    return margin * leverage * priceChangeRatio;
  }

  /// Current position equity (`margin + pnl`) at [currentPrice].
  double positionEquity(double currentPrice) => margin + pnl(currentPrice);

  /// Return on isolated margin in percent (`pnl / margin * 100`).
  double roiPercent(double currentPrice) {
    if (margin <= 0) return 0.0;
    return (pnl(currentPrice) / margin) * 100.0;
  }
}

/// Compact summary of a recently closed trade displayed as a mini badge on the HUD/chart.
class RecentTrade {
  const RecentTrade({
    required this.realizedPnl,
    required this.roiPercent,
    required this.wasLiquidated,
    required this.bonusApplied,
  });

  final double realizedPnl;
  final double roiPercent;
  final bool wasLiquidated;
  final double bonusApplied;

  bool get isProfit => realizedPnl > 0 && !wasLiquidated;
}
