import 'futures_position.dart';
import 'game_event.dart';
import 'loan.dart';
import 'market_phase.dart';

/// Overall lifecycle state of the current game session.
enum GameStatus {
  playing,
  won,
  lost,
}

/// Specific reason why the game ended.
enum GameOverReason {
  none,
  financialFreedom,
  timeExpired,
  bankruptcy;

  /// Lithuanian summary explaining the game outcome.
  String get descriptionLt {
    switch (this) {
      case GameOverReason.none:
        return '';
      case GameOverReason.financialFreedom:
        return 'Sveikiname! Jūsų pasyvios pajamos padengia visas būtinąsias išlaidas ir paskolų palūkanas – išėjote į pensiją!';
      case GameOverReason.timeExpired:
        return 'Baigėsi 10 žaidimo metų (40 ketvirčių) laikas, o finansinė laisvė nebuvo pasiekta.';
      case GameOverReason.bankruptcy:
        return 'Bankrotas! Išnaudojote greitosios paskolos limitą ir nebeturite turto minusui padengti.';
    }
  }
}

/// Tracks a player's spot ownership and cost basis for a single asset.
class SpotHolding {
  const SpotHolding({
    required this.assetId,
    required this.quantity,
    required this.averageBuyPrice,
  });

  final String assetId;
  final double quantity;
  final double averageBuyPrice;

  SpotHolding copyWith({
    String? assetId,
    double? quantity,
    double? averageBuyPrice,
  }) {
    return SpotHolding(
      assetId: assetId ?? this.assetId,
      quantity: quantity ?? this.quantity,
      averageBuyPrice: averageBuyPrice ?? this.averageBuyPrice,
    );
  }
}

/// Summary snapshot of the most recently resolved quarter.
class QuarterSummary {
  const QuarterSummary({
    required this.resolvedQuarter,
    required this.marketPhase,
    required this.salaryReceived,
    required this.passiveIncomeReceived,
    required this.expensesPaid,
    required this.loanPaymentsPaid,
    required this.taxPaid,
    required this.fundingFeesPaid,
    required this.liquidatedCount,
    required this.inflationApplied,
    this.emergencyLoanTaken = 0.0,
    this.macroEvent,
    this.event,
  });

  final int resolvedQuarter;
  final MarketPhase marketPhase;
  final double salaryReceived;
  final double passiveIncomeReceived;
  final double expensesPaid;
  final double loanPaymentsPaid;
  final double taxPaid;
  final double fundingFeesPaid;
  final int liquidatedCount;
  final bool inflationApplied;
  final double emergencyLoanTaken;
  final GameEvent? macroEvent;
  final GameEvent? event;
}

/// Immutable snapshot of all player financial and progression state.
class PlayerState {
  const PlayerState({
    this.currentQuarter = 1,
    this.maxQuarters = 40,
    this.cash = 5000.0,
    this.quarterlySalary = 4500.0,
    this.essentialExpenses = 3000.0,
    this.energy = 100,
    this.actionPoints = 3,
    this.maxActionPoints = 3,
    this.yearlyRealizedProfit = 0.0,
    this.totalTaxPaid = 0.0,
    this.investmentLoanAnnualRate = 0.06,
    this.holdings = const <String, SpotHolding>{},
    this.futuresPositions = const <FuturesPosition>[],
    this.loans = const <Loan>[],
    this.status = GameStatus.playing,
    this.gameOverReason = GameOverReason.none,
    this.currentMacroEvent,
    this.pendingLifeEvent,
    this.lastEvent,
    this.lastQuarterSummary,
  });

  /// Current quarter index (1..40, corresponding to Year 1 Q1 through Year 10 Q4).
  final int currentQuarter;

  /// Total quarters available to achieve retirement (10 years = 40 quarters).
  final int maxQuarters;

  /// Liquid cash balance in EUR.
  final double cash;

  /// Active employment salary earned each quarter in EUR.
  final double quarterlySalary;

  /// Mandatory living expenses deducted each quarter in EUR.
  final double essentialExpenses;

  /// Player energy percentage (0..100).
  final int energy;

  /// Remaining action points for the current quarter.
  final int actionPoints;

  /// Maximum action points restored every quarter.
  final int maxActionPoints;

  /// Cumulative realized profit/loss during the current game year for Q4 tax calculation.
  final double yearlyRealizedProfit;

  /// Cumulative capital gains tax paid across the game.
  final double totalTaxPaid;

  /// Current variable annual interest rate for investment loans (starts at 6% = 0.06).
  final double investmentLoanAnnualRate;

  /// Spot holdings keyed by asset ID.
  final Map<String, SpotHolding> holdings;

  /// Open isolated-margin futures positions.
  final List<FuturesPosition> futuresPositions;

  /// Active loans.
  final List<Loan> loans;

  final GameStatus status;
  final GameOverReason gameOverReason;

  /// Active macroeconomic news card for the current quarter.
  final GameEvent? currentMacroEvent;

  /// Pending life event card awaiting player decision; locks "Next Quarter" until resolved.
  final GameEvent? pendingLifeEvent;

  /// Most recently resolved event.
  final GameEvent? lastEvent;

  final QuarterSummary? lastQuarterSummary;

  /// 1-indexed game year (1..10).
  int get currentYear => ((currentQuarter - 1) ~/ 4) + 1;

  /// 1-indexed quarter within the current year (1..4).
  int get quarterInYear => ((currentQuarter - 1) % 4) + 1;

  /// Whether the current quarter is Q4 (annual tax and inflation trigger).
  bool get isQ4 => quarterInYear == 4;

  /// Whether the game has reached a terminal win or loss state.
  bool get isGameOver => status != GameStatus.playing;

  /// Whether a life event card must be resolved before advancing to the next quarter.
  bool get hasPendingLifeEvent => pendingLifeEvent != null;

  /// Held spot quantity for [assetId].
  double quantityOf(String assetId) => holdings[assetId]?.quantity ?? 0.0;

  /// Total remaining debt across all active loans.
  double get totalLoanDebt =>
      loans.fold(0.0, (sum, loan) => sum + loan.principal);

  /// Remaining principal for a specific [LoanType].
  double loanBalanceOf(LoanType type) => loans
      .where((loan) => loan.type == type)
      .fold(0.0, (sum, loan) => sum + loan.principal);

  /// Remaining principal of investment loans.
  double get investmentLoanBalance => loanBalanceOf(LoanType.investment);

  /// Remaining principal of emergency rescue loans.
  double get emergencyLoanBalance => loanBalanceOf(LoanType.emergency);

  PlayerState copyWith({
    int? currentQuarter,
    int? maxQuarters,
    double? cash,
    double? quarterlySalary,
    double? essentialExpenses,
    int? energy,
    int? actionPoints,
    int? maxActionPoints,
    double? yearlyRealizedProfit,
    double? totalTaxPaid,
    double? investmentLoanAnnualRate,
    Map<String, SpotHolding>? holdings,
    List<FuturesPosition>? futuresPositions,
    List<Loan>? loans,
    GameStatus? status,
    GameOverReason? gameOverReason,
    GameEvent? currentMacroEvent,
    bool clearCurrentMacroEvent = false,
    GameEvent? pendingLifeEvent,
    bool clearPendingLifeEvent = false,
    GameEvent? lastEvent,
    bool clearLastEvent = false,
    QuarterSummary? lastQuarterSummary,
  }) {
    return PlayerState(
      currentQuarter: currentQuarter ?? this.currentQuarter,
      maxQuarters: maxQuarters ?? this.maxQuarters,
      cash: cash ?? this.cash,
      quarterlySalary: quarterlySalary ?? this.quarterlySalary,
      essentialExpenses: essentialExpenses ?? this.essentialExpenses,
      energy: energy ?? this.energy,
      actionPoints: actionPoints ?? this.actionPoints,
      maxActionPoints: maxActionPoints ?? this.maxActionPoints,
      yearlyRealizedProfit: yearlyRealizedProfit ?? this.yearlyRealizedProfit,
      totalTaxPaid: totalTaxPaid ?? this.totalTaxPaid,
      investmentLoanAnnualRate:
          investmentLoanAnnualRate ?? this.investmentLoanAnnualRate,
      holdings: holdings ?? this.holdings,
      futuresPositions: futuresPositions ?? this.futuresPositions,
      loans: loans ?? this.loans,
      status: status ?? this.status,
      gameOverReason: gameOverReason ?? this.gameOverReason,
      currentMacroEvent: clearCurrentMacroEvent
          ? null
          : (currentMacroEvent ?? this.currentMacroEvent),
      pendingLifeEvent: clearPendingLifeEvent
          ? null
          : (pendingLifeEvent ?? this.pendingLifeEvent),
      lastEvent: clearLastEvent ? null : (lastEvent ?? this.lastEvent),
      lastQuarterSummary: lastQuarterSummary ?? this.lastQuarterSummary,
    );
  }
}
