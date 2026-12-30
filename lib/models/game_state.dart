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
    required this.selectedLeverage,
    required this.phase,
    this.openPosition,
    this.activeEvent,
    this.lastClosedPnl,
    this.tradesCount = 0,
    this.newRecordAchieved = false,
  });

  /// Realized cash balance in EUR (starts at 1,000 €).
  final double balance;

  /// All-time highest balance achieved across sessions (persisted via SharedPreferences).
  final double bestBalance;

  /// Victory threshold in EUR (1,000,000 €).
  final double targetBalance;

  /// Remaining countdown time in seconds (starts at 180.0 = 3:00).
  final double remainingSeconds;

  /// Live market price in USD (starts around 50,000 $).
  final double currentPrice;
  final double previousPrice;

  /// Rolling window of recent prices rendered by the live neon chart.
  final List<double> priceHistory;

  /// Selected leverage multiplier (1x, 5x, 20x, 50x).
  final int selectedLeverage;

  final GamePhase phase;

  /// Currently open all-in position (at most 1 open at a time).
  final TradePosition? openPosition;

  /// Currently active market news event (if any).
  final MarketEvent? activeEvent;

  /// Realized PnL from the most recently closed trade (for flash feedback).
  final double? lastClosedPnl;

  final int tradesCount;
  final bool newRecordAchieved;

  bool get isGameOver => phase != GamePhase.playing;
  bool get hasOpenPosition => openPosition != null;

  /// Live unrealized PnL of the open position, or 0 if flat.
  double get unrealizedPnl => openPosition?.pnl(currentPrice) ?? 0.0;

  /// Live unrealized ROI% of the open position, or 0 if flat.
  double get unrealizedRoiPercent =>
      openPosition?.roiPercent(currentPrice) ?? 0.0;

  /// Live total equity (balance when flat, or collateral + unrealized PnL when open).
  double get liveEquity =>
      openPosition != null ? openPosition!.equity(currentPrice) : balance;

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
    int? selectedLeverage,
    GamePhase? phase,
    TradePosition? openPosition,
    bool clearOpenPosition = false,
    MarketEvent? activeEvent,
    bool clearActiveEvent = false,
    double? lastClosedPnl,
    bool clearLastClosedPnl = false,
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
      selectedLeverage: selectedLeverage ?? this.selectedLeverage,
      phase: phase ?? this.phase,
      openPosition:
          clearOpenPosition ? null : (openPosition ?? this.openPosition),
      activeEvent:
          clearActiveEvent ? null : (activeEvent ?? this.activeEvent),
      lastClosedPnl:
          clearLastClosedPnl ? null : (lastClosedPnl ?? this.lastClosedPnl),
      tradesCount: tradesCount ?? this.tradesCount,
      newRecordAchieved: newRecordAchieved ?? this.newRecordAchieved,
    );
  }
}
