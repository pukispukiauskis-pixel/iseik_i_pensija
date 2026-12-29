import 'dart:math';

import '../models/asset.dart';
import '../models/market_phase.dart';

/// Market phase drift and systematic volatility parameters per quarter.
class _PhaseParameters {
  const _PhaseParameters({
    required this.meanReturn,
    required this.marketVolatility,
    required this.wickMultiplier,
  });

  final double meanReturn;
  final double marketVolatility;
  final double wickMultiplier;
}

/// Simulates macroeconomic market regimes using a Markov chain and generates
/// quarterly asset closing prices, price history entries, and intra-quarter low/high wicks.
class MarketEngine {
  MarketEngine({
    Random? random,
    MarketPhase initialPhase = MarketPhase.bull,
  })  : _random = random ?? Random(),
        _currentPhase = initialPhase;

  /// Markov transition probability matrix between quarterly market phases.
  static const Map<MarketPhase, Map<MarketPhase, double>> transitionMatrix = {
    MarketPhase.bull: {
      MarketPhase.bull: 0.65,
      MarketPhase.sideways: 0.20,
      MarketPhase.bear: 0.12,
      MarketPhase.crisis: 0.03,
    },
    MarketPhase.sideways: {
      MarketPhase.bull: 0.30,
      MarketPhase.sideways: 0.45,
      MarketPhase.bear: 0.20,
      MarketPhase.crisis: 0.05,
    },
    MarketPhase.bear: {
      MarketPhase.bull: 0.15,
      MarketPhase.sideways: 0.25,
      MarketPhase.bear: 0.45,
      MarketPhase.crisis: 0.15,
    },
    MarketPhase.crisis: {
      MarketPhase.bull: 0.10,
      MarketPhase.sideways: 0.25,
      MarketPhase.bear: 0.35,
      MarketPhase.crisis: 0.30,
    },
  };

  static const Map<MarketPhase, _PhaseParameters> _phaseParams = {
    MarketPhase.bull: _PhaseParameters(
      meanReturn: 0.045,
      marketVolatility: 0.030,
      wickMultiplier: 1.0,
    ),
    MarketPhase.sideways: _PhaseParameters(
      meanReturn: 0.005,
      marketVolatility: 0.020,
      wickMultiplier: 0.9,
    ),
    MarketPhase.bear: _PhaseParameters(
      meanReturn: -0.045,
      marketVolatility: 0.040,
      wickMultiplier: 1.25,
    ),
    MarketPhase.crisis: _PhaseParameters(
      meanReturn: -0.110,
      marketVolatility: 0.060,
      wickMultiplier: 1.65,
    ),
  };

  final Random _random;
  MarketPhase _currentPhase;

  /// Current active macroeconomic market phase.
  MarketPhase get currentPhase => _currentPhase;

  /// Forces the market phase (useful for scripted events or deterministic tests).
  void setPhase(MarketPhase phase) {
    _currentPhase = phase;
  }

  /// Samples the next [MarketPhase] according to the Markov transition matrix.
  MarketPhase nextPhase() {
    final probabilities = transitionMatrix[_currentPhase]!;
    final roll = _random.nextDouble();
    var cumulative = 0.0;
    for (final entry in probabilities.entries) {
      cumulative += entry.value;
      if (roll <= cumulative) {
        _currentPhase = entry.key;
        return _currentPhase;
      }
    }
    _currentPhase = probabilities.keys.last;
    return _currentPhase;
  }

  /// Advances market regime by one quarter and returns updated asset snapshots
  /// with newly generated [Asset.price], [Asset.quarterLow], [Asset.quarterHigh],
  /// and appended [Asset.priceHistory].
  List<Asset> simulateNextQuarter(
    List<Asset> assets, {
    MarketPhase? overridePhase,
    Map<String, double> macroModifiers = const <String, double>{},
  }) {
    final activePhase = overridePhase != null
        ? (_currentPhase = overridePhase)
        : nextPhase();
    final params = _phaseParams[activePhase]!;

    // Shared macroeconomic shock affecting all assets scaled by their beta.
    final marketShock = _nextGaussian() * params.marketVolatility;

    return assets.map((asset) {
      final systematicReturn = (params.meanReturn + marketShock) * asset.beta;
      final idiosyncraticReturn = _nextGaussian() * asset.volatility;
      final baseReturn =
          (systematicReturn + idiosyncraticReturn).clamp(-0.65, 1.50);

      final macroModifier =
          (macroModifiers[asset.id] ?? 0.0) + (macroModifiers['*'] ?? 0.0);

      final openPrice = asset.price;
      final preMacroClose = max(0.01, openPrice * (1.0 + baseReturn));
      final closePrice = max(0.01, preMacroClose * (1.0 + macroModifier));

      // Generate intra-quarter low/high wick spikes beyond open/close bounds.
      final wickScale = asset.volatility * params.wickMultiplier;
      final downWickFactor = (0.20 + _random.nextDouble() * 0.80) * wickScale;
      final upWickFactor = (0.20 + _random.nextDouble() * 0.80) * wickScale;

      final bodyLow = min(openPrice, closePrice);
      final bodyHigh = max(openPrice, closePrice);

      final quarterLow = max(0.01, bodyLow * (1.0 - downWickFactor));
      final quarterHigh = bodyHigh * (1.0 + upWickFactor);

      final baseHistory = asset.priceHistory.isEmpty
          ? <double>[openPrice]
          : asset.priceHistory;
      final updatedHistory = List<double>.unmodifiable(
        <double>[...baseHistory, closePrice],
      );

      return asset.copyWith(
        previousPrice: openPrice,
        price: closePrice,
        quarterLow: quarterLow,
        quarterHigh: quarterHigh,
        priceHistory: updatedHistory,
      );
    }).toList(growable: false);
  }

  /// Generates a standard normal random sample N(0, 1) using Box-Muller transform.
  double _nextGaussian() {
    var u1 = _random.nextDouble();
    while (u1 <= 1e-12) {
      u1 = _random.nextDouble();
    }
    final u2 = _random.nextDouble();
    return sqrt(-2.0 * log(u1)) * cos(2.0 * pi * u2);
  }
}
