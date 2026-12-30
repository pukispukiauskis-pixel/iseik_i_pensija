import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../models/models.dart';
import 'record_storage.dart';

/// Real-time 60 FPS arcade crypto trading engine managing price wave simulation,
/// dynamic market shock events, leveraged all-in LONG/SHORT trades, liquidations,
/// 3-minute countdown, and best balance record persistence.
class TradingEngine extends ChangeNotifier {
  TradingEngine({
    Random? random,
    this.recordStorage,
    double initialBalance = defaultInitialBalance,
    double initialPrice = defaultInitialPrice,
  }) : _random = random ?? Random() {
    _state = _buildFreshState(
      balance: initialBalance,
      bestBalance: initialBalance,
      startPrice: initialPrice,
    );
    _scheduleNextEventDelay();
  }

  static const double defaultInitialBalance = 1000.0;
  static const double millionaireTarget = 1000000.0;
  static const double sessionDurationSeconds = 180.0;
  static const double defaultInitialPrice = 50000.0;
  static const List<int> allowedLeverages = <int>[1, 5, 20, 50];
  static const int maxHistoryPoints = 160;

  final Random _random;
  final RecordStorage? recordStorage;

  late GameState _state;
  double _momentum = 0.0;
  double _wavePhase = 0.0;
  double _secondsUntilNextEvent = 16.0;
  double _sampleAccumulator = 0.0;
  Future<void> _persistQueue = Future<void>.value();

  GameState get state => _state;

  /// Waits for any pending asynchronous record saves to complete.
  Future<void> flushRecord() => _persistQueue;

  /// Loads persisted `bestBalance` from [RecordStorage] on app startup.
  Future<void> loadRecord() async {
    final storage = recordStorage;
    if (storage == null) return;
    final stored = await storage.loadBestBalance(
      fallback: _state.bestBalance,
    );
    if (stored > _state.bestBalance) {
      _state = _state.copyWith(bestBalance: stored);
      notifyListeners();
    }
  }

  /// Selects leverage multiplier (`1x`, `5x`, `20x`, `50x`). Locked while a position is open.
  void selectLeverage(int leverage) {
    if (_state.isGameOver || _state.hasOpenPosition) return;
    if (!allowedLeverages.contains(leverage)) return;
    if (_state.selectedLeverage == leverage) return;

    _state = _state.copyWith(selectedLeverage: leverage);
    notifyListeners();
  }

  /// Opens an all-in LONG or SHORT position using the entire current balance.
  bool openPosition(PositionSide side) {
    if (_state.isGameOver || _state.hasOpenPosition) return false;
    if (_state.balance <= 0.0) return false;

    final position = TradePosition(
      side: side,
      entryPrice: _state.currentPrice,
      collateral: _state.balance,
      leverage: _state.selectedLeverage,
    );

    _state = _state.copyWith(
      openPosition: position,
      clearLastClosedPnl: true,
    );
    notifyListeners();
    return true;
  }

  /// Closes the currently open position, realizes PnL, updates best balance, and checks win/liquidation.
  double? closePosition() {
    final pos = _state.openPosition;
    if (_state.isGameOver || pos == null) return null;

    final realizedPnl = pos.pnl(_state.currentPrice);
    final newBalance = max(0.0, _state.balance + realizedPnl);

    var bestBalance = _state.bestBalance;
    var newRecord = _state.newRecordAchieved;
    if (newBalance > bestBalance) {
      bestBalance = newBalance;
      newRecord = true;
      _persistBestBalance(bestBalance);
    }

    var phase = GamePhase.playing;
    if (newBalance <= 0.0) {
      phase = GamePhase.liquidated;
    } else if (newBalance >= _state.targetBalance) {
      phase = GamePhase.won;
    }

    _state = _state.copyWith(
      balance: newBalance,
      bestBalance: bestBalance,
      phase: phase,
      clearOpenPosition: true,
      lastClosedPnl: realizedPnl,
      tradesCount: _state.tradesCount + 1,
      newRecordAchieved: newRecord,
    );
    notifyListeners();
    return realizedPnl;
  }

  /// Advances the live simulation by [dtSeconds] (called at ~30–60 FPS by UI Ticker).
  void step(double dtSeconds) {
    if (_state.isGameOver || dtSeconds <= 0.0) return;

    // Clamp large frame spikes (e.g., app resume) to keep physics smooth.
    final dt = min(dtSeconds, 0.1);
    final nextRemaining = max(0.0, _state.remainingSeconds - dt);

    // Update or trigger dynamic Market Events every 15–25 seconds.
    var activeEvent = _state.activeEvent;
    if (activeEvent != null) {
      final updatedEvent = activeEvent.copyWith(
        remainingSeconds: activeEvent.remainingSeconds - dt,
      );
      if (updatedEvent.isExpired) {
        activeEvent = null;
        _scheduleNextEventDelay();
      } else {
        activeEvent = updatedEvent;
      }
    } else {
      _secondsUntilNextEvent -= dt;
      if (_secondsUntilNextEvent <= 0.0) {
        activeEvent = _spawnRandomMarketEvent();
      }
    }

    // Generate organic crypto price wave with momentum, cyclical wave, Gaussian noise, and event bias.
    _wavePhase += dt * (1.1 + _random.nextDouble() * 0.4);
    final wavePush = sin(_wavePhase) * 0.0022;
    final eventDrift = activeEvent?.driftPerSecond ?? 0.0;
    final volMult = activeEvent?.volatilityMultiplier ?? 1.0;

    // Smooth momentum with gentle mean reversion + occasional sharp crypto impulses.
    final noise = _nextGaussian() * 0.0068 * volMult * sqrt(dt);
    final impulse =
        _random.nextDouble() < (0.015 * dt * 60) ? _nextGaussian() * 0.0055 * volMult : 0.0;
    _momentum = (_momentum * pow(0.30, dt)) + (wavePush + eventDrift) * dt + noise * 0.35;

    final pctReturn = (_momentum + noise + impulse).clamp(-0.045, 0.045);
    final nextPrice = max(1000.0, _state.currentPrice * (1.0 + pctReturn));

    _sampleAccumulator += dt;
    final shouldAppendPoint = _sampleAccumulator >= 0.05; // ~20 chart points/sec
    if (shouldAppendPoint) {
      _sampleAccumulator = 0.0;
    }

    _applyTickInternal(
      newPrice: nextPrice,
      remainingSeconds: nextRemaining,
      activeEvent: activeEvent,
      appendHistoryPoint: shouldAppendPoint,
    );
  }

  /// Directly applies a specific [newPrice] tick (ideal for deterministic unit tests).
  void applyPriceTick(double newPrice) {
    if (_state.isGameOver) return;
    _applyTickInternal(
      newPrice: max(0.01, newPrice),
      remainingSeconds: _state.remainingSeconds,
      activeEvent: _state.activeEvent,
      appendHistoryPoint: true,
    );
  }

  /// Triggers a specific [MarketEventType] immediately (useful for testing or scripted moments).
  void triggerMarketEvent(MarketEventType type) {
    if (_state.isGameOver) return;
    _state = _state.copyWith(activeEvent: _createMarketEvent(type));
    notifyListeners();
  }

  /// Resets the trading session back to 1,000 € and 3:00 timer while keeping `bestBalance`.
  void resetSession() {
    _momentum = 0.0;
    _wavePhase = 0.0;
    _sampleAccumulator = 0.0;
    _scheduleNextEventDelay();
    _state = _buildFreshState(
      balance: defaultInitialBalance,
      bestBalance: _state.bestBalance,
      startPrice: defaultInitialPrice,
    );
    notifyListeners();
  }

  void _applyTickInternal({
    required double newPrice,
    required double remainingSeconds,
    required MarketEvent? activeEvent,
    required bool appendHistoryPoint,
  }) {
    final history = List<double>.from(_state.priceHistory);
    if (appendHistoryPoint || history.isEmpty) {
      history.add(newPrice);
      if (history.length > maxHistoryPoints) {
        history.removeAt(0);
      }
    } else {
      history[history.length - 1] = newPrice;
    }

    var balance = _state.balance;
    var bestBalance = _state.bestBalance;
    var newRecord = _state.newRecordAchieved;
    var openPos = _state.openPosition;
    var phase = _state.phase;
    var tradesCount = _state.tradesCount;
    var lastClosedPnl = _state.lastClosedPnl;

    // Evaluate live liquidation and millionaire victory on open position.
    if (openPos != null) {
      final livePnl = openPos.pnl(newPrice);
      final liveEquity = openPos.collateral + livePnl;

      if (liveEquity <= 0.0) {
        // Instant LIQUIDATION when unrealized loss hits -100%.
        balance = 0.0;
        openPos = null;
        phase = GamePhase.liquidated;
        lastClosedPnl = -_state.balance;
        tradesCount += 1;
      } else if (liveEquity >= _state.targetBalance) {
        // Instant MILLIONAIRE victory upon crossing 1,000,000 €!
        balance = liveEquity;
        openPos = null;
        phase = GamePhase.won;
        lastClosedPnl = livePnl;
        tradesCount += 1;
        if (balance > bestBalance) {
          bestBalance = balance;
          newRecord = true;
          _persistBestBalance(bestBalance);
        }
      }
    }

    // Handle 3:00 timer expiry.
    if (phase == GamePhase.playing && remainingSeconds <= 0.0) {
      if (openPos != null) {
        final finalPnl = openPos.pnl(newPrice);
        balance = max(0.0, balance + finalPnl);
        openPos = null;
        lastClosedPnl = finalPnl;
        tradesCount += 1;
      }
      if (balance > bestBalance) {
        bestBalance = balance;
        newRecord = true;
        _persistBestBalance(bestBalance);
      }
      if (balance >= _state.targetBalance) {
        phase = GamePhase.won;
      } else if (balance <= 0.0) {
        phase = GamePhase.liquidated;
      } else {
        phase = GamePhase.timeUp;
      }
    }

    _state = _state.copyWith(
      balance: balance,
      bestBalance: bestBalance,
      remainingSeconds: remainingSeconds,
      currentPrice: newPrice,
      previousPrice: _state.currentPrice,
      priceHistory: List<double>.unmodifiable(history),
      phase: phase,
      openPosition: openPos,
      clearOpenPosition: openPos == null,
      activeEvent: activeEvent,
      clearActiveEvent: activeEvent == null,
      lastClosedPnl: lastClosedPnl,
      tradesCount: tradesCount,
      newRecordAchieved: newRecord,
    );
    notifyListeners();
  }

  GameState _buildFreshState({
    required double balance,
    required double bestBalance,
    required double startPrice,
  }) {
    // Seed 50 smooth initial points so the live chart immediately looks active.
    final seedHistory = <double>[];
    var p = startPrice;
    for (var i = 0; i < 49; i++) {
      seedHistory.add(p);
      p = max(1000.0, p * (1.0 + sin(i * 0.28) * 0.0008 + (_random.nextDouble() - 0.5) * 0.0012));
    }
    seedHistory.add(startPrice);

    return GameState(
      balance: balance,
      bestBalance: max(balance, bestBalance),
      targetBalance: millionaireTarget,
      remainingSeconds: sessionDurationSeconds,
      currentPrice: startPrice,
      previousPrice: seedHistory[seedHistory.length - 2],
      priceHistory: List<double>.unmodifiable(seedHistory),
      selectedLeverage: 5,
      phase: GamePhase.playing,
    );
  }

  void _scheduleNextEventDelay() {
    // Trigger a dynamic market event every 15–25 seconds.
    _secondsUntilNextEvent = 15.0 + _random.nextDouble() * 10.0;
  }

  MarketEvent _spawnRandomMarketEvent() {
    final values = MarketEventType.values;
    final picked = values[_random.nextInt(values.length)];
    return _createMarketEvent(picked);
  }

  MarketEvent _createMarketEvent(MarketEventType type) {
    final duration = 5.0 + _random.nextDouble() * 3.0; // 5–8 seconds
    switch (type) {
      case MarketEventType.whaleBuy:
        return MarketEvent(
          type: type,
          headlineLt: 'BANGINIS PERKA! 🚀',
          driftPerSecond: 0.022,
          volatilityMultiplier: 1.85,
          totalDurationSeconds: duration,
          remainingSeconds: duration,
          accentColorHex: 0xFF10B981,
        );
      case MarketEventType.exchangePanic:
        return MarketEvent(
          type: type,
          headlineLt: 'BIRŽOS PANIKA! 📉',
          driftPerSecond: -0.022,
          volatilityMultiplier: 2.0,
          totalDurationSeconds: duration,
          remainingSeconds: duration,
          accentColorHex: 0xFFF43F5E,
        );
      case MarketEventType.fedAnnouncement:
        return MarketEvent(
          type: type,
          headlineLt: 'FED PRANEŠIMAS ⚡',
          driftPerSecond: 0.0,
          volatilityMultiplier: 3.1,
          totalDurationSeconds: duration,
          remainingSeconds: duration,
          accentColorHex: 0xFFFACC15,
        );
      case MarketEventType.etfApproved:
        final etfDuration = 6.5 + _random.nextDouble() * 1.5;
        return MarketEvent(
          type: type,
          headlineLt: 'ETF PATVIRTINTAS! 🟢',
          driftPerSecond: 0.017,
          volatilityMultiplier: 1.55,
          totalDurationSeconds: etfDuration,
          remainingSeconds: etfDuration,
          accentColorHex: 0xFF22D3EE,
        );
      case MarketEventType.fudNews:
        return MarketEvent(
          type: type,
          headlineLt: 'FUD NAUJIENA 🔴',
          driftPerSecond: -0.018,
          volatilityMultiplier: 1.9,
          totalDurationSeconds: duration,
          remainingSeconds: duration,
          accentColorHex: 0xFFEF4444,
        );
    }
  }

  void _persistBestBalance(double best) {
    final storage = recordStorage;
    if (storage == null) return;
    _persistQueue = _persistQueue
        .catchError((_) {})
        .then((_) => storage.saveBestBalance(best));
    unawaited(_persistQueue);
  }

  double _nextGaussian() {
    var u1 = _random.nextDouble();
    while (u1 <= 1e-12) {
      u1 = _random.nextDouble();
    }
    final u2 = _random.nextDouble();
    return sqrt(-2.0 * log(u1)) * cos(2.0 * pi * u2);
  }
}
