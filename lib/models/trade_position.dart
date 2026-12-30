import 'dart:math';

/// Direction of an active arcade all-in leveraged trade.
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

/// Represents a single active all-in leveraged position.
class TradePosition {
  const TradePosition({
    required this.side,
    required this.entryPrice,
    required this.collateral,
    required this.leverage,
  });

  final PositionSide side;

  /// Underlying asset price in USD at the moment the position was opened.
  final double entryPrice;

  /// Player's balance staked on this all-in position in EUR.
  final double collateral;

  /// Selected leverage multiplier (1x, 5x, 20x, 50x).
  final int leverage;

  /// Exact price where unrealized loss reaches -100% (`collateral + pnl == 0`).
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
  /// LONG:  `collateral * leverage * ((currentPrice - entryPrice) / entryPrice)`
  /// SHORT: `collateral * leverage * ((entryPrice - currentPrice) / entryPrice)`
  double pnl(double currentPrice) {
    if (entryPrice <= 0) return 0.0;
    final priceChangeRatio = switch (side) {
      PositionSide.long => (currentPrice - entryPrice) / entryPrice,
      PositionSide.short => (entryPrice - currentPrice) / entryPrice,
    };
    return collateral * leverage * priceChangeRatio;
  }

  /// Current equity (`collateral + pnl`) at [currentPrice].
  double equity(double currentPrice) => collateral + pnl(currentPrice);

  /// Return on investment in percent (`pnl / collateral * 100`).
  double roiPercent(double currentPrice) {
    if (collateral <= 0) return 0.0;
    return (pnl(currentPrice) / collateral) * 100.0;
  }
}
