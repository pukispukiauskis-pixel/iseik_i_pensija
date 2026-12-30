import 'dart:math';

import 'market_event.dart';
import 'trade_position.dart';

/// Lifecycle phase of a 3-minute Crypto Wave trading session.
enum GamePhase {
  playing,
  won,
  liquidated,
  timeUp,
}

/// Immutable snapshot of the real-time arcade trading state.
class GameState {
  const GameState({
    required this.balance,
    required this.bestBalance,
    required this.targetBalance,
    required this.remainingSeconds,
    required this.currentPrice,
    required this.previousPrice,
    required this.priceHistory,
    required this.emaHistory,
    required this.selectedLeverage,
    required this.betPercent,
    required this.speedMultiplier,
    required this.phase,
    this.openPosition,
    this.activeEvent,
    this.winStreak = 0,
    this.recentTrades = const <RecentTrade>[],
    this.lastClosedPnl,
    this.lastClosedWasLiquidated = false,
    this.lastStreakBonusEarned = 0.0,
    this.tradesCount = 0,
    this.newRecordAchieved = false,
  });

  /// Total realized cash balance when flat; when a position is open, represents
  /// the full balance prior to closing (of which `openPosition.margin` is locked
  /// and `balance - openPosition.margin` remains safe).
  final double balance;

  /// All-time highest balance achieved across sessions (persisted via SharedPreferences).
  final double bestBalance;

  /// Victory threshold in EUR (1,000,000 €).
  final double targetBalance;

  /// Remaining countdown time in seconds (starts at 180.0 = 3:00, ticks in real time).
  final double remainingSeconds;

  /// Live market price in USD (starts around 50,000 $).
  final double currentPrice;
  final double previousPrice;

  /// Rolling window of recent prices rendered by the live neon chart.
  final List<double> priceHistory;

  /// 20-period Exponential Moving Average (EMA) aligned 1:1 with [priceHistory].
  final List<double> emaHistory;

  /// Selected leverage multiplier (1x, 5x, 20x, 50x).
  final int selectedLeverage;

  /// Selected isolated margin allocation fraction (0.25, 0.50, or 1.00).
  final double betPercent;

  /// Chart & price speed multiplier (0.5x, 1.0x, or 2.0x).
  final double speedMultiplier;

  final GamePhase phase;

  /// Currently open isolated-margin position (at most 1 open at a time).
  final TradePosition? openPosition;

  /// Currently active market news event (if any).
  final MarketEvent? activeEvent;

  /// Consecutive profitable closed trades (resets to 0 on loss or liquidation).
  final int winStreak;

  /// Up to 4 most recently closed trades for compact HUD/chart badges.
  final List<RecentTrade> recentTrades;

  /// Realized PnL from the most recently closed or liquidated trade.
  final double? lastClosedPnl;
  final bool lastClosedWasLiquidated;
  final double lastStreakBonusEarned;

  final int tradesCount;
  final bool newRecordAchieved;

  bool get isGameOver => phase != GamePhase.playing;
  bool get hasOpenPosition => openPosition != null;

  /// Safe unallocated portion of balance protected from isolated liquidation.
  double get safeBalance => openPosition != null
      ? max(0.0, balance - openPosition!.margin)
      : balance;

  /// Live unrealized PnL of the open position, or 0 if flat.
  double get unrealizedPnl => openPosition?.pnl(currentPrice) ?? 0.0;

  /// Live unrealized ROI% relative to isolated margin, or 0 if flat.
  double get unrealizedRoiPercent =>
      openPosition?.roiPercent(currentPrice) ?? 0.0;

  /// Live total equity (`safeBalance + max(0, margin + pnl)`).
  double get liveEquity => openPosition != null
      ? safeBalance + max(0.0, openPosition!.positionEquity(currentPrice))
      : balance;

  /// Active streak bonus rate (0% for streak 0–1, +10% per level from 2+, max +50% at 6+).
  double get currentStreakBonusRate =>
      winStreak >= 2 ? min(0.50, (winStreak - 1) * 0.10) : 0.0;

  /// Progress 0.0..1.0 toward 1,000,000 €.
  double get millionaireProgress => targetBalance > 0
      ? (liveEquity / targetBalance).clamp(0.0, 1.0)
      : 1.0;

  GameState copyWith({
    double? balance,
    double? bestBalance,
    double? targetBalance,
    double? remainingSeconds,
    double? currentPrice,
    double? previousPrice,
    List<double>? priceHistory,
    List<double>? emaHistory,
    int? selectedLeverage,
    double? betPercent,
    double? speedMultiplier,
    GamePhase? phase,
    TradePosition? openPosition,
    bool clearOpenPosition = false,
    MarketEvent? activeEvent,
    bool clearActiveEvent = false,
    int? winStreak,
    List<RecentTrade>? recentTrades,
    double? lastClosedPnl,
    bool clearLastClosedPnl = false,
    bool? lastClosedWasLiquidated,
    double? lastStreakBonusEarned,
    int? tradesCount,
    bool? newRecordAchieved,
  }) {
    return GameState(
      balance: balance ?? this.balance,
      bestBalance: bestBalance ?? this.bestBalance,
      targetBalance: targetBalance ?? this.targetBalance,
      remainingSeconds: remainingSeconds ?? this.remainingSeconds,
      currentPrice: currentPrice ?? this.currentPrice,
      previousPrice: previousPrice ?? this.previousPrice,
      priceHistory: priceHistory ?? this.priceHistory,
      emaHistory: emaHistory ?? this.emaHistory,
      selectedLeverage: selectedLeverage ?? this.selectedLeverage,
      betPercent: betPercent ?? this.betPercent,
      speedMultiplier: speedMultiplier ?? this.speedMultiplier,
      phase: phase ?? this.phase,
      openPosition:
          clearOpenPosition ? null : (openPosition ?? this.openPosition),
      activeEvent:
          clearActiveEvent ? null : (activeEvent ?? this.activeEvent),
      winStreak: winStreak ?? this.winStreak,
      recentTrades: recentTrades ?? this.recentTrades,
      lastClosedPnl:
          clearLastClosedPnl ? null : (lastClosedPnl ?? this.lastClosedPnl),
      lastClosedWasLiquidated:
          lastClosedWasLiquidated ?? this.lastClosedWasLiquidated,
      lastStreakBonusEarned:
          lastStreakBonusEarned ?? this.lastStreakBonusEarned,
      tradesCount: tradesCount ?? this.tradesCount,
      newRecordAchieved: newRecordAchieved ?? this.newRecordAchieved,
    );
  }
}
