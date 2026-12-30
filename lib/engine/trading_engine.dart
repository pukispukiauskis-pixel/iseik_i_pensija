import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../models/models.dart';
import 'record_storage.dart';

/// Result returned when closing a position manually or via isolated liquidation.
class TradeCloseOutcome {
  const TradeCloseOutcome({
    required this.realizedPnl,
    required this.streakBonusEarned,
    required this.wasLiquidated,
    required this.newWinStreak,
  });

  final double realizedPnl;
  final double streakBonusEarned;
  final bool wasLiquidated;
  final int newWinStreak;
}

/// Real-time 60 FPS arcade crypto trading engine featuring smooth 3–8 second
/// momentum/wave physics, 20-point EMA trend line, 0.5x/1x/2x speed control,
/// isolated margin bet sizing (25%/50%/100%), Win Streak bonuses, and record storage.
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
    _pickNextWaveTrend(initial: true);
  }

  static const double defaultInitialBalance = 1000.0;
  static const double millionaireTarget = 1000000.0;
  static const double sessionDurationSeconds = 180.0;
  static const double defaultInitialPrice = 50000.0;
  static const List<int> allowedLeverages = <int>[1, 5, 20, 50];
  static const List<double> allowedBetPercents = <double>[0.25, 0.50, 1.0];
  static const List<double> allowedSpeeds = <double>[0.5, 1.0, 2.0];
  static const int maxHistoryPoints = 160;
  static const int emaPeriod = 20;
  static const double _emaAlpha = 2.0 / (emaPeriod + 1);
  static const int maxRecentTrades = 4;

  final Random _random;
  final RecordStorage? recordStorage;

  late GameState _state;

  // Smooth inertia / wave physics state
  double _velocity = 0.0;
  double _targetTrendVelocity = 0.0014;
  double _trendRemainingSeconds = 5.0;
  int _trendDirection = 1;
  double _microWavePhase = 0.0;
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

  /// Selects isolated margin bet size (`25%`, `50%`, `100%`). Locked while a position is open.
  void selectBetPercent(double percent) {
    if (_state.isGameOver || _state.hasOpenPosition) return;
    if (!allowedBetPercents.contains(percent)) return;
    if (_state.betPercent == percent) return;

    _state = _state.copyWith(betPercent: percent);
    notifyListeners();
  }

  /// Sets chart & price speed multiplier (`0.5x`, `1x`, `2x`). Countdown timer stays real-time.
  void selectSpeed(double speed) {
    if (!allowedSpeeds.contains(speed)) return;
    if (_state.speedMultiplier == speed) return;

    _state = _state.copyWith(speedMultiplier: speed);
    notifyListeners();
  }

  /// Cycles chart speed `0.5x -> 1x -> 2x -> 0.5x`.
  void cycleSpeed() {
    final currentIdx = allowedSpeeds.indexOf(_state.speedMultiplier);
    final nextIdx = (currentIdx + 1) % allowedSpeeds.length;
    selectSpeed(allowedSpeeds[nextIdx]);
  }

  /// Opens an isolated-margin LONG or SHORT position risking `balance * betPercent`.
  bool openPosition(PositionSide side) {
    if (_state.isGameOver || _state.hasOpenPosition) return false;
    if (_state.balance < 1.0) return false;

    final margin = _state.balance * _state.betPercent;
    if (margin <= 0.0) return false;

    final position = TradePosition(
      side: side,
      entryPrice: _state.currentPrice,
      margin: margin,
      leverage: _state.selectedLeverage,
      betPercent: _state.betPercent,
    );

    _state = _state.copyWith(
      openPosition: position,
      clearLastClosedPnl: true,
      lastClosedWasLiquidated: false,
      lastStreakBonusEarned: 0.0,
    );
    notifyListeners();
    return true;
  }

  /// Closes the open position, applies Win Streak bonus (if profitable), updates recent trades,
  /// persists new high scores, and checks victory or total bankruptcy.
  TradeCloseOutcome? closePosition() {
    final pos = _state.openPosition;
    if (_state.isGameOver || pos == null) return null;

    final rawPnl = pos.pnl(_state.currentPrice);
    final isLiquidated = pos.margin + rawPnl <= 0.0;

    if (isLiquidated) {
      return _executeIsolatedLiquidation(pos);
    }

    var newStreak = _state.winStreak;
    var streakBonus = 0.0;
    var totalRealizedPnl = rawPnl;

    if (rawPnl > 0.0) {
      newStreak += 1;
      if (newStreak >= 2) {
        final bonusRate = min(0.50, (newStreak - 1) * 0.10);
        streakBonus = rawPnl * bonusRate;
        totalRealizedPnl = rawPnl + streakBonus;
      }
    } else {
      newStreak = 0;
    }

    final newBalance = max(0.0, _state.balance + totalRealizedPnl);
    final roi = pos.margin > 0 ? (totalRealizedPnl / pos.margin) * 100.0 : 0.0;

    var bestBalance = _state.bestBalance;
    var newRecord = _state.newRecordAchieved;
    if (newBalance > bestBalance) {
      bestBalance = newBalance;
      newRecord = true;
      _persistBestBalance(bestBalance);
    }

    var phase = GamePhase.playing;
    if (newBalance < 1.0) {
      phase = GamePhase.liquidated;
    } else if (newBalance >= _state.targetBalance) {
      phase = GamePhase.won;
    }

    final updatedRecent = _appendRecentTrade(
      _state.recentTrades,
      RecentTrade(
        realizedPnl: totalRealizedPnl,
        roiPercent: roi,
        wasLiquidated: false,
        bonusApplied: streakBonus,
      ),
    );

    _state = _state.copyWith(
      balance: newBalance,
      bestBalance: bestBalance,
      phase: phase,
      clearOpenPosition: true,
      winStreak: newStreak,
      recentTrades: updatedRecent,
      lastClosedPnl: totalRealizedPnl,
      lastClosedWasLiquidated: false,
      lastStreakBonusEarned: streakBonus,
      tradesCount: _state.tradesCount + 1,
      newRecordAchieved: newRecord,
    );
    notifyListeners();

    return TradeCloseOutcome(
      realizedPnl: totalRealizedPnl,
      streakBonusEarned: streakBonus,
      wasLiquidated: false,
      newWinStreak: newStreak,
    );
  }

  /// Advances the live simulation by [dtSeconds] (called at ~60 FPS by UI Ticker).
  /// Countdown ticks in real time (`dtSeconds`), while chart waves and events scale by `speedMultiplier`.
  void step(double dtSeconds) {
    if (_state.isGameOver || dtSeconds <= 0.0) return;

    final realDt = min(dtSeconds, 0.1);
    final simDt = realDt * _state.speedMultiplier;
    final nextRemaining = max(0.0, _state.remainingSeconds - realDt);

    // Update or trigger dynamic Market Events every 15–25 real/sim seconds.
    var activeEvent = _state.activeEvent;
    if (activeEvent != null) {
      final updatedEvent = activeEvent.copyWith(
        remainingSeconds: activeEvent.remainingSeconds - realDt,
      );
      if (updatedEvent.isExpired) {
        activeEvent = null;
        _scheduleNextEventDelay();
      } else {
        activeEvent = updatedEvent;
      }
    } else {
      _secondsUntilNextEvent -= realDt;
      if (_secondsUntilNextEvent <= 0.0) {
        activeEvent = _spawnRandomMarketEvent();
      }
    }

    // Smooth inertia + 3–8 second readable market waves (3–4x gentler base speed than v2.0.0).
    _trendRemainingSeconds -= simDt;
    if (_trendRemainingSeconds <= 0.0) {
      _pickNextWaveTrend();
    }

    _microWavePhase += simDt * 1.35;
    final harmonicRipple = sin(_microWavePhase) * 0.00045;
    final eventDrift = activeEvent?.driftPerSecond ?? 0.0;
    final volMult = activeEvent?.volatilityMultiplier ?? 1.0;

    // Velocity glides smoothly toward target wave velocity so turns are readable and fair.
    final desiredVelocity = _targetTrendVelocity + eventDrift + harmonicRipple;
    final smoothing = min(1.0, simDt * 2.1);
    _velocity += (desiredVelocity - _velocity) * smoothing;

    // Gentle organic micro-noise (kept subtle so 20x/50x positions are genuinely controllable).
    final microNoise = _nextGaussian() * 0.0014 * volMult * sqrt(simDt);
    final pctReturn = (_velocity * simDt + microNoise).clamp(-0.015, 0.015);
    final nextPrice = max(1000.0, _state.currentPrice * (1.0 + pctReturn));

    _sampleAccumulator += simDt;
    final shouldAppendPoint = _sampleAccumulator >= 0.055; // smooth ~18 pts/s at 1x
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

  /// Triggers a specific [MarketEventType] immediately.
  void triggerMarketEvent(MarketEventType type) {
    if (_state.isGameOver) return;
    _state = _state.copyWith(activeEvent: _createMarketEvent(type));
    notifyListeners();
  }

  /// Resets the trading session back to 1,000 € and 3:00 timer while keeping `bestBalance` and speed.
  void resetSession() {
    _velocity = 0.0;
    _microWavePhase = 0.0;
    _sampleAccumulator = 0.0;
    _scheduleNextEventDelay();
    _pickNextWaveTrend(initial: true);
    _state = _buildFreshState(
      balance: defaultInitialBalance,
      bestBalance: _state.bestBalance,
      startPrice: defaultInitialPrice,
      speedMultiplier: _state.speedMultiplier,
      betPercent: _state.betPercent,
    );
    notifyListeners();
  }

  TradeCloseOutcome _executeIsolatedLiquidation(TradePosition pos) {
    final remainingBalance = max(0.0, _state.balance - pos.margin);
    final isTotalBankruptcy = remainingBalance < 1.0;
    final finalBalance = isTotalBankruptcy ? 0.0 : remainingBalance;

    final updatedRecent = _appendRecentTrade(
      _state.recentTrades,
      RecentTrade(
        realizedPnl: -pos.margin,
        roiPercent: -100.0,
        wasLiquidated: true,
        bonusApplied: 0.0,
      ),
    );

    _state = _state.copyWith(
      balance: finalBalance,
      phase: isTotalBankruptcy ? GamePhase.liquidated : GamePhase.playing,
      clearOpenPosition: true,
      winStreak: 0,
      recentTrades: updatedRecent,
      lastClosedPnl: -pos.margin,
      lastClosedWasLiquidated: true,
      lastStreakBonusEarned: 0.0,
      tradesCount: _state.tradesCount + 1,
    );
    notifyListeners();

    return TradeCloseOutcome(
      realizedPnl: -pos.margin,
      streakBonusEarned: 0.0,
      wasLiquidated: true,
      newWinStreak: 0,
    );
  }

  void _applyTickInternal({
    required double newPrice,
    required double remainingSeconds,
    required MarketEvent? activeEvent,
    required bool appendHistoryPoint,
  }) {
    final history = List<double>.from(_state.priceHistory);
    final emaList = List<double>.from(_state.emaHistory);

    if (appendHistoryPoint || history.isEmpty) {
      history.add(newPrice);
      final prevEma = emaList.isEmpty ? newPrice : emaList.last;
      emaList.add(_emaAlpha * newPrice + (1.0 - _emaAlpha) * prevEma);

      if (history.length > maxHistoryPoints) {
        history.removeAt(0);
      }
      if (emaList.length > maxHistoryPoints) {
        emaList.removeAt(0);
      }
    } else {
      history[history.length - 1] = newPrice;
      final baseEma = emaList.length >= 2
          ? emaList[emaList.length - 2]
          : (emaList.isEmpty ? newPrice : emaList.last);
      if (emaList.isEmpty) {
        emaList.add(newPrice);
      } else {
        emaList[emaList.length - 1] =
            _emaAlpha * newPrice + (1.0 - _emaAlpha) * baseEma;
      }
    }

    var balance = _state.balance;
    var bestBalance = _state.bestBalance;
    var newRecord = _state.newRecordAchieved;
    var openPos = _state.openPosition;
    var phase = _state.phase;
    var winStreak = _state.winStreak;
    var recentTrades = _state.recentTrades;
    var tradesCount = _state.tradesCount;
    var lastClosedPnl = _state.lastClosedPnl;
    var lastClosedWasLiquidated = _state.lastClosedWasLiquidated;
    var lastStreakBonusEarned = _state.lastStreakBonusEarned;

    // Evaluate live isolated liquidation and millionaire victory on open position.
    if (openPos != null) {
      final livePnl = openPos.pnl(newPrice);
      final posEquity = openPos.margin + livePnl;
      final safeBal = max(0.0, balance - openPos.margin);
      final totalEquity = safeBal + max(0.0, posEquity);

      if (posEquity <= 0.0) {
        // Isolated liquidation: only lose staked margin! Game ends only if remaining balance < 1 €.
        balance = safeBal < 1.0 ? 0.0 : safeBal;
        phase = safeBal < 1.0 ? GamePhase.liquidated : GamePhase.playing;
        lastClosedPnl = -openPos.margin;
        lastClosedWasLiquidated = true;
        lastStreakBonusEarned = 0.0;
        winStreak = 0;
        tradesCount += 1;
        recentTrades = _appendRecentTrade(
          recentTrades,
          RecentTrade(
            realizedPnl: -openPos.margin,
            roiPercent: -100.0,
            wasLiquidated: true,
            bonusApplied: 0.0,
          ),
        );
        openPos = null;
      } else if (totalEquity >= _state.targetBalance) {
        // Instant MILLIONAIRE victory upon crossing 1,000,000 €!
        winStreak += 1;
        final bonusRate =
            winStreak >= 2 ? min(0.50, (winStreak - 1) * 0.10) : 0.0;
        final bonus = livePnl > 0 ? livePnl * bonusRate : 0.0;
        final realized = livePnl + bonus;
        balance = balance + realized;
        phase = GamePhase.won;
        lastClosedPnl = realized;
        lastClosedWasLiquidated = false;
        lastStreakBonusEarned = bonus;
        tradesCount += 1;
        recentTrades = _appendRecentTrade(
          recentTrades,
          RecentTrade(
            realizedPnl: realized,
            roiPercent: openPos.margin > 0 ? (realized / openPos.margin) * 100 : 0,
            wasLiquidated: false,
            bonusApplied: bonus,
          ),
        );
        openPos = null;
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
        lastClosedPnl = finalPnl;
        lastClosedWasLiquidated = openPos.margin + finalPnl <= 0.0;
        openPos = null;
        tradesCount += 1;
      }
      if (balance > bestBalance) {
        bestBalance = balance;
        newRecord = true;
        _persistBestBalance(bestBalance);
      }
      if (balance >= _state.targetBalance) {
        phase = GamePhase.won;
      } else if (balance < 1.0) {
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
      emaHistory: List<double>.unmodifiable(emaList),
      phase: phase,
      openPosition: openPos,
      clearOpenPosition: openPos == null,
      activeEvent: activeEvent,
      clearActiveEvent: activeEvent == null,
      winStreak: winStreak,
      recentTrades: recentTrades,
      lastClosedPnl: lastClosedPnl,
      lastClosedWasLiquidated: lastClosedWasLiquidated,
      lastStreakBonusEarned: lastStreakBonusEarned,
      tradesCount: tradesCount,
      newRecordAchieved: newRecord,
    );
    notifyListeners();
  }

  GameState _buildFreshState({
    required double balance,
    required double bestBalance,
    required double startPrice,
    double speedMultiplier = 1.0,
    double betPercent = 0.50,
  }) {
    // Seed 50 smooth wave points + aligned 20-point EMA so the chart is immediately readable.
    final seedHistory = <double>[];
    final seedEma = <double>[];
    var p = startPrice;
    var ema = startPrice;
    for (var i = 0; i < 49; i++) {
      seedHistory.add(p);
      ema = i == 0 ? p : (_emaAlpha * p + (1.0 - _emaAlpha) * ema);
      seedEma.add(ema);
      p = max(1000.0, p * (1.0 + sin(i * 0.22) * 0.00045));
    }
    seedHistory.add(startPrice);
    ema = _emaAlpha * startPrice + (1.0 - _emaAlpha) * ema;
    seedEma.add(ema);

    return GameState(
      balance: balance,
      bestBalance: max(balance, bestBalance),
      targetBalance: millionaireTarget,
      remainingSeconds: sessionDurationSeconds,
      currentPrice: startPrice,
      previousPrice: seedHistory[seedHistory.length - 2],
      priceHistory: List<double>.unmodifiable(seedHistory),
      emaHistory: List<double>.unmodifiable(seedEma),
      selectedLeverage: 5,
      betPercent: betPercent,
      speedMultiplier: speedMultiplier,
      phase: GamePhase.playing,
    );
  }

  void _pickNextWaveTrend({bool initial = false}) {
    if (initial) {
      _trendDirection = _random.nextBool() ? 1 : -1;
    } else {
      // Alternate wave direction ~78% of the time for clear, readable market swings.
      if (_random.nextDouble() < 0.78) {
        _trendDirection = -_trendDirection;
      }
    }
    // 3–8 second waves with gentle readable slope (~0.10%–0.24% per second).
    _trendRemainingSeconds = 3.0 + _random.nextDouble() * 5.0;
    final magnitude = 0.0010 + _random.nextDouble() * 0.0014;
    _targetTrendVelocity = _trendDirection * magnitude;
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
          driftPerSecond: 0.0055,
          volatilityMultiplier: 1.6,
          totalDurationSeconds: duration,
          remainingSeconds: duration,
          accentColorHex: 0xFF10B981,
        );
      case MarketEventType.exchangePanic:
        return MarketEvent(
          type: type,
          headlineLt: 'BIRŽOS PANIKA! 📉',
          driftPerSecond: -0.0055,
          volatilityMultiplier: 1.75,
          totalDurationSeconds: duration,
          remainingSeconds: duration,
          accentColorHex: 0xFFF43F5E,
        );
      case MarketEventType.fedAnnouncement:
        return MarketEvent(
          type: type,
          headlineLt: 'FED PRANEŠIMAS ⚡',
          driftPerSecond: 0.0,
          volatilityMultiplier: 2.6,
          totalDurationSeconds: duration,
          remainingSeconds: duration,
          accentColorHex: 0xFFFACC15,
        );
      case MarketEventType.etfApproved:
        final etfDuration = 6.5 + _random.nextDouble() * 1.5;
        return MarketEvent(
          type: type,
          headlineLt: 'ETF PATVIRTINTAS! 🟢',
          driftPerSecond: 0.0042,
          volatilityMultiplier: 1.35,
          totalDurationSeconds: etfDuration,
          remainingSeconds: etfDuration,
          accentColorHex: 0xFF22D3EE,
        );
      case MarketEventType.fudNews:
        return MarketEvent(
          type: type,
          headlineLt: 'FUD NAUJIENA 🔴',
          driftPerSecond: -0.0045,
          volatilityMultiplier: 1.65,
          totalDurationSeconds: duration,
          remainingSeconds: duration,
          accentColorHex: 0xFFEF4444,
        );
    }
  }

  List<RecentTrade> _appendRecentTrade(
    List<RecentTrade> current,
    RecentTrade entry,
  ) {
    final next = <RecentTrade>[entry, ...current];
    if (next.length > maxRecentTrades) {
      return List<RecentTrade>.unmodifiable(next.sublist(0, maxRecentTrades));
    }
    return List<RecentTrade>.unmodifiable(next);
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
