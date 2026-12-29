import 'dart:math';

import '../models/asset.dart';
import '../models/futures_position.dart';

/// Result returned when opening a new isolated-margin futures position.
class FuturesOpenResult {
  const FuturesOpenResult({
    required this.position,
    required this.openFee,
    required this.totalCashRequired,
  });

  final FuturesPosition position;
  final double openFee;
  final double totalCashRequired;
}

/// Result returned when closing an existing futures position voluntarily.
class FuturesCloseResult {
  const FuturesCloseResult({
    required this.payout,
    required this.closeFee,
    required this.realizedPnl,
  });

  /// Net cash returned to the player's balance (clamped at >= 0 for isolated margin).
  final double payout;

  /// Closing trading fee (0.06% of closing notional value).
  final double closeFee;

  /// Realized profit/loss including open fee, close fee, and funding fees.
  final double realizedPnl;
}

/// Aggregated result of processing all open futures positions for one quarter.
class FuturesQuarterStepResult {
  const FuturesQuarterStepResult({
    required this.survivingPositions,
    required this.liquidatedPositions,
    required this.totalFundingFeesCharged,
    required this.realizedPnlFromLiquidations,
  });

  final List<FuturesPosition> survivingPositions;
  final List<FuturesPosition> liquidatedPositions;
  final double totalFundingFeesCharged;
  final double realizedPnlFromLiquidations;
}

/// Handles isolated-margin futures pricing, fees, funding deductions, and liquidations.
class FuturesEngine {
  const FuturesEngine();

  /// Supported leverage multipliers.
  static const List<int> allowedLeverages = <int>[2, 3, 5, 10];

  /// Open and close trading fee: 0.06% of notional value.
  static const double tradingFeeRate = 0.0006;

  /// Maintenance Margin Rate (MMR): 0.5% of notional value.
  static const double maintenanceMarginRate = 0.005;

  /// Quarterly funding fee: 1.5% of notional value deducted from isolated margin.
  static const double quarterlyFundingRate = 0.015;

  /// Calculates the 0.06% trading fee for a given notional value.
  double calculateFee(double notionalValue) => notionalValue * tradingFeeRate;

  /// Calculates the quarterly funding fee deducted from isolated margin.
  double calculateQuarterlyFundingFee(FuturesPosition position) =>
      position.notionalValue * quarterlyFundingRate;

  /// Computes the dynamic isolated-margin liquidation price.
  ///
  /// For Long:  entryPrice - (margin - maintenanceMargin) / quantity
  /// For Short: entryPrice + (margin - maintenanceMargin) / quantity
  double calculateLiquidationPrice({
    required PositionSide side,
    required double entryPrice,
    required double quantity,
    required double margin,
    double mmr = maintenanceMarginRate,
  }) {
    if (quantity <= 0 || entryPrice <= 0) {
      throw ArgumentError('quantity and entryPrice must be positive.');
    }

    final notional = quantity * entryPrice;
    final maintenanceMargin = notional * mmr;
    final bufferPerUnit = (margin - maintenanceMargin) / quantity;

    final rawLiquidationPrice = switch (side) {
      PositionSide.long => entryPrice - bufferPerUnit,
      PositionSide.short => entryPrice + bufferPerUnit,
    };

    return max(0.0, rawLiquidationPrice);
  }

  /// Opens a new isolated-margin futures position and returns the position plus fee breakdown.
  FuturesOpenResult openPosition({
    required String id,
    required Asset asset,
    required PositionSide side,
    required double margin,
    required int leverage,
    required int openedQuarter,
  }) {
    if (!allowedLeverages.contains(leverage)) {
      throw ArgumentError(
        'Unsupported leverage: $leverage. Allowed: $allowedLeverages',
      );
    }
    if (margin <= 0) {
      throw ArgumentError('Margin must be positive.');
    }
    if (asset.price <= 0) {
      throw ArgumentError('Asset price must be positive.');
    }

    final notionalValue = margin * leverage;
    final quantity = notionalValue / asset.price;
    final openFee = calculateFee(notionalValue);
    final liquidationPrice = calculateLiquidationPrice(
      side: side,
      entryPrice: asset.price,
      quantity: quantity,
      margin: margin,
      mmr: maintenanceMarginRate,
    );

    final position = FuturesPosition(
      id: id,
      assetId: asset.id,
      assetName: asset.name,
      side: side,
      entryPrice: asset.price,
      quantity: quantity,
      leverage: leverage,
      initialMargin: margin,
      margin: margin,
      openFee: openFee,
      totalFundingPaid: 0.0,
      maintenanceMarginRate: maintenanceMarginRate,
      liquidationPrice: liquidationPrice,
      openedQuarter: openedQuarter,
    );

    return FuturesOpenResult(
      position: position,
      openFee: openFee,
      totalCashRequired: margin + openFee,
    );
  }

  /// Voluntarily closes an isolated-margin position at [closePrice].
  FuturesCloseResult closePosition({
    required FuturesPosition position,
    required double closePrice,
  }) {
    final closeNotional = position.quantity * closePrice;
    final closeFee = calculateFee(closeNotional);
    final grossEquity = position.equity(closePrice);
    final payout = max(0.0, grossEquity - closeFee);
    final realizedPnl = payout - position.initialMargin - position.openFee;

    return FuturesCloseResult(
      payout: payout,
      closeFee: closeFee,
      realizedPnl: realizedPnl,
    );
  }

  /// Returns true if intra-quarter wick extremes triggered liquidation.
  ///
  /// Long positions liquidate when [quarterLow] <= liquidationPrice.
  /// Short positions liquidate when [quarterHigh] >= liquidationPrice.
  bool isLiquidatedByWick({
    required FuturesPosition position,
    required double quarterLow,
    required double quarterHigh,
  }) {
    switch (position.side) {
      case PositionSide.long:
        return quarterLow <= position.liquidationPrice;
      case PositionSide.short:
        return quarterHigh >= position.liquidationPrice;
    }
  }

  /// Evaluates all open futures positions for a newly simulated quarter:
  /// 1. Checks intra-quarter wick liquidation (`quarterLow` for Long, `quarterHigh` for Short).
  /// 2. Deducts the 1.5% quarterly funding fee from remaining margin for surviving positions.
  /// 3. Recalculates dynamic liquidation price and liquidates if margin erodes below MMR
  ///    or if the closing price breaches the updated liquidation price.
  FuturesQuarterStepResult processQuarter({
    required List<FuturesPosition> positions,
    required Map<String, Asset> assetsById,
  }) {
    final surviving = <FuturesPosition>[];
    final liquidated = <FuturesPosition>[];
    var totalFundingFees = 0.0;
    var realizedPnlFromLiquidations = 0.0;

    for (final position in positions) {
      final asset = assetsById[position.assetId];
      if (asset == null) {
        surviving.add(position);
        continue;
      }

      // Step 1: Check intra-quarter wick liquidation against current liquidation price.
      if (isLiquidatedByWick(
        position: position,
        quarterLow: asset.quarterLow,
        quarterHigh: asset.quarterHigh,
      )) {
        liquidated.add(position);
        realizedPnlFromLiquidations -= (position.initialMargin + position.openFee);
        continue;
      }

      // Step 2: Deduct 1.5% quarterly funding fee from isolated margin.
      final fundingFee = calculateQuarterlyFundingFee(position);
      final updatedMargin = position.margin - fundingFee;
      final updatedTotalFunding = position.totalFundingPaid + fundingFee;
      totalFundingFees += fundingFee;

      // Step 3: Recalculate dynamic liquidation price with reduced margin.
      final updatedLiquidationPrice = calculateLiquidationPrice(
        side: position.side,
        entryPrice: position.entryPrice,
        quantity: position.quantity,
        margin: updatedMargin,
        mmr: position.maintenanceMarginRate,
      );

      final updatedPosition = position.copyWith(
        margin: updatedMargin,
        totalFundingPaid: updatedTotalFunding,
        liquidationPrice: updatedLiquidationPrice,
      );

      // Liquidate if margin dropped to or below maintenance margin, or if closing
      // price now breaches the tighter dynamic liquidation price.
      final breachedAfterFunding = switch (updatedPosition.side) {
        PositionSide.long => asset.price <= updatedLiquidationPrice,
        PositionSide.short => asset.price >= updatedLiquidationPrice,
      };

      if (updatedMargin <= updatedPosition.maintenanceMargin ||
          breachedAfterFunding) {
        liquidated.add(updatedPosition);
        realizedPnlFromLiquidations -=
            (updatedPosition.initialMargin + updatedPosition.openFee);
      } else {
        surviving.add(updatedPosition);
      }
    }

    return FuturesQuarterStepResult(
      survivingPositions: surviving,
      liquidatedPositions: liquidated,
      totalFundingFeesCharged: totalFundingFees,
      realizedPnlFromLiquidations: realizedPnlFromLiquidations,
    );
  }
}
