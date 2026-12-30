import 'ai_opponent.dart';
import 'futures_position.dart';
import 'game_event.dart';
import 'loan.dart';
import 'market_phase.dart';
import 'player_profile.dart';

/// Overall lifecycle state of the current game session.
enum GameStatus {
  playing,
  won,
  lost;

  String toJson() => name;

  static GameStatus fromJson(String? value) {
    return GameStatus.values.firstWhere(
      (s) => s.name == value,
      orElse: () => GameStatus.playing,
    );
  }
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

  String toJson() => name;

  static GameOverReason fromJson(String? value) {
    return GameOverReason.values.firstWhere(
      (r) => r.name == value,
      orElse: () => GameOverReason.none,
    );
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

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'assetId': assetId,
      'quantity': quantity,
      'averageBuyPrice': averageBuyPrice,
    };
  }

  factory SpotHolding.fromJson(Map<String, dynamic> json) {
    return SpotHolding(
      assetId: json['assetId'] as String,
      quantity: (json['quantity'] as num).toDouble(),
      averageBuyPrice: (json['averageBuyPrice'] as num).toDouble(),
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
    this.burnoutTriggered = false,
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
  final bool burnoutTriggered;
  final GameEvent? macroEvent;
  final GameEvent? event;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'resolvedQuarter': resolvedQuarter,
      'marketPhase': marketPhase.toJson(),
      'salaryReceived': salaryReceived,
      'passiveIncomeReceived': passiveIncomeReceived,
      'expensesPaid': expensesPaid,
      'loanPaymentsPaid': loanPaymentsPaid,
      'taxPaid': taxPaid,
      'fundingFeesPaid': fundingFeesPaid,
      'liquidatedCount': liquidatedCount,
      'inflationApplied': inflationApplied,
      'emergencyLoanTaken': emergencyLoanTaken,
      'burnoutTriggered': burnoutTriggered,
      'macroEvent': macroEvent?.toJson(),
      'event': event?.toJson(),
    };
  }

  factory QuarterSummary.fromJson(Map<String, dynamic> json) {
    final macroJson = json['macroEvent'] as Map<String, dynamic>?;
    final eventJson = json['event'] as Map<String, dynamic>?;

    return QuarterSummary(
      resolvedQuarter: (json['resolvedQuarter'] as num).toInt(),
      marketPhase: MarketPhase.fromJson(json['marketPhase'] as String?),
      salaryReceived: (json['salaryReceived'] as num).toDouble(),
      passiveIncomeReceived: (json['passiveIncomeReceived'] as num).toDouble(),
      expensesPaid: (json['expensesPaid'] as num).toDouble(),
      loanPaymentsPaid: (json['loanPaymentsPaid'] as num).toDouble(),
      taxPaid: (json['taxPaid'] as num).toDouble(),
      fundingFeesPaid: (json['fundingFeesPaid'] as num).toDouble(),
      liquidatedCount: (json['liquidatedCount'] as num).toInt(),
      inflationApplied: json['inflationApplied'] as bool? ?? false,
      emergencyLoanTaken:
          (json['emergencyLoanTaken'] as num?)?.toDouble() ?? 0.0,
      burnoutTriggered: json['burnoutTriggered'] as bool? ?? false,
      macroEvent: macroJson != null ? GameEvent.fromJson(macroJson) : null,
      event: eventJson != null ? GameEvent.fromJson(eventJson) : null,
    );
  }
}

/// Immutable snapshot of all player financial, profile, and city progression state.
class PlayerState {
  const PlayerState({
    this.profile = const PlayerProfile(),
    this.lastCityLocationId = 'home',
    this.boardPosition = 0,
    this.lastDiceRoll = 0,
    this.aiOpponents = const <AiOpponent>[],
    this.ownedPropertyIds = const <String>[],
    this.currentQuarter = 1,
    this.maxQuarters = 40,
    this.cash = 5000.0,
    this.quarterlySalary = 4500.0,
    this.essentialExpenses = 3000.0,
    this.energy = 100,
    this.actionPoints = 3,
    this.maxActionPoints = 3,
    this.isBurnedOut = false,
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

  /// Energy threshold below which the burnout penalty triggers on nextQuarter().
  static const int burnoutEnergyThreshold = 20;

  /// Reduced action points awarded when entering a quarter in burnout.
  static const int burnoutActionPoints = 1;

  /// Custom player profile (name, initial monthly salary/expenses, avatar style).
  final PlayerProfile profile;

  /// ID of the last city building location visited by the player's avatar.
  final String lastCityLocationId;

  /// Current board tile index (0..15) on the 16-tile futuristic game board.
  final int boardPosition;

  /// Most recent dice roll value (1..6, or 0 before first roll).
  final int lastDiceRoll;

  /// Active AI rivals moving around the same 16-tile board.
  final List<AiOpponent> aiOpponents;

  /// IDs of purchasable Real Estate / Business buildings currently owned on the city map.
  final List<String> ownedPropertyIds;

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

  /// Maximum action points restored every quarter when not burned out.
  final int maxActionPoints;

  /// Whether the player entered the current quarter under the burnout penalty (1 AP).
  final bool isBurnedOut;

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

  /// Lithuanian seasonal name corresponding to Q1..Q4.
  String get seasonNameLt {
    switch (quarterInYear) {
      case 1:
        return 'Pavasaris';
      case 2:
        return 'Vasara';
      case 3:
        return 'Ruduo';
      default:
        return 'Žiema';
    }
  }

  /// Whether the current quarter is Q4 (annual tax and inflation trigger).
  bool get isQ4 => quarterInYear == 4;

  /// Whether the game has reached a terminal win or loss state.
  bool get isGameOver => status != GameStatus.playing;

  /// Whether a life event card must be resolved before advancing to the next quarter.
  bool get hasPendingLifeEvent => pendingLifeEvent != null;

  /// Whether energy is critically low (< 20%) and will trigger burnout next quarter.
  bool get isBurnoutRisk => energy < burnoutEnergyThreshold;

  /// Whether the player owns the city property identified by [propertyId].
  bool ownsProperty(String propertyId) => ownedPropertyIds.contains(propertyId);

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
    PlayerProfile? profile,
    String? lastCityLocationId,
    int? boardPosition,
    int? lastDiceRoll,
    List<AiOpponent>? aiOpponents,
    List<String>? ownedPropertyIds,
    int? currentQuarter,
    int? maxQuarters,
    double? cash,
    double? quarterlySalary,
    double? essentialExpenses,
    int? energy,
    int? actionPoints,
    int? maxActionPoints,
    bool? isBurnedOut,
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
    bool clearLastQuarterSummary = false,
  }) {
    return PlayerState(
      profile: profile ?? this.profile,
      lastCityLocationId: lastCityLocationId ?? this.lastCityLocationId,
      boardPosition: boardPosition ?? this.boardPosition,
      lastDiceRoll: lastDiceRoll ?? this.lastDiceRoll,
      aiOpponents: aiOpponents ?? this.aiOpponents,
      ownedPropertyIds: ownedPropertyIds ?? this.ownedPropertyIds,
      currentQuarter: currentQuarter ?? this.currentQuarter,
      maxQuarters: maxQuarters ?? this.maxQuarters,
      cash: cash ?? this.cash,
      quarterlySalary: quarterlySalary ?? this.quarterlySalary,
      essentialExpenses: essentialExpenses ?? this.essentialExpenses,
      energy: energy ?? this.energy,
      actionPoints: actionPoints ?? this.actionPoints,
      maxActionPoints: maxActionPoints ?? this.maxActionPoints,
      isBurnedOut: isBurnedOut ?? this.isBurnedOut,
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
      lastQuarterSummary: clearLastQuarterSummary
          ? null
          : (lastQuarterSummary ?? this.lastQuarterSummary),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'profile': profile.toJson(),
      'lastCityLocationId': lastCityLocationId,
      'boardPosition': boardPosition,
      'lastDiceRoll': lastDiceRoll,
      'aiOpponents':
          aiOpponents.map((ai) => ai.toJson()).toList(growable: false),
      'ownedPropertyIds': ownedPropertyIds,
      'currentQuarter': currentQuarter,
      'maxQuarters': maxQuarters,
      'cash': cash,
      'quarterlySalary': quarterlySalary,
      'essentialExpenses': essentialExpenses,
      'energy': energy,
      'actionPoints': actionPoints,
      'maxActionPoints': maxActionPoints,
      'isBurnedOut': isBurnedOut,
      'yearlyRealizedProfit': yearlyRealizedProfit,
      'totalTaxPaid': totalTaxPaid,
      'investmentLoanAnnualRate': investmentLoanAnnualRate,
      'holdings': holdings.map((k, v) => MapEntry(k, v.toJson())),
      'futuresPositions':
          futuresPositions.map((p) => p.toJson()).toList(growable: false),
      'loans': loans.map((l) => l.toJson()).toList(growable: false),
      'status': status.toJson(),
      'gameOverReason': gameOverReason.toJson(),
      'currentMacroEvent': currentMacroEvent?.toJson(),
      'pendingLifeEvent': pendingLifeEvent?.toJson(),
      'lastEvent': lastEvent?.toJson(),
      'lastQuarterSummary': lastQuarterSummary?.toJson(),
    };
  }

  factory PlayerState.fromJson(Map<String, dynamic> json) {
    final rawHoldings =
        json['holdings'] as Map<String, dynamic>? ?? const <String, dynamic>{};
    final holdings = rawHoldings.map(
      (key, value) =>
          MapEntry(key, SpotHolding.fromJson(value as Map<String, dynamic>)),
    );

    final rawFutures =
        json['futuresPositions'] as List<dynamic>? ?? const <dynamic>[];
    final futures = rawFutures
        .map((item) => FuturesPosition.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);

    final rawLoans = json['loans'] as List<dynamic>? ?? const <dynamic>[];
    final loans = rawLoans
        .map((item) => Loan.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);

    final rawProperties =
        json['ownedPropertyIds'] as List<dynamic>? ?? const <dynamic>[];
    final ownedProperties = rawProperties.map((e) => e as String).toList();

    final rawAi = json['aiOpponents'] as List<dynamic>? ?? const <dynamic>[];
    final aiList = rawAi
        .map((item) => AiOpponent.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);

    final profileJson = json['profile'] as Map<String, dynamic>?;
    final macroJson = json['currentMacroEvent'] as Map<String, dynamic>?;
    final pendingJson = json['pendingLifeEvent'] as Map<String, dynamic>?;
    final lastEventJson = json['lastEvent'] as Map<String, dynamic>?;
    final summaryJson = json['lastQuarterSummary'] as Map<String, dynamic>?;

    return PlayerState(
      profile: profileJson != null
          ? PlayerProfile.fromJson(profileJson)
          : const PlayerProfile(),
      lastCityLocationId: (json['lastCityLocationId'] as String?) ?? 'home',
      boardPosition: (json['boardPosition'] as num?)?.toInt() ?? 0,
      lastDiceRoll: (json['lastDiceRoll'] as num?)?.toInt() ?? 0,
      aiOpponents: aiList,
      ownedPropertyIds: List<String>.unmodifiable(ownedProperties),
      currentQuarter: (json['currentQuarter'] as num?)?.toInt() ?? 1,
      maxQuarters: (json['maxQuarters'] as num?)?.toInt() ?? 40,
      cash: (json['cash'] as num?)?.toDouble() ?? 5000.0,
      quarterlySalary: (json['quarterlySalary'] as num?)?.toDouble() ?? 4500.0,
      essentialExpenses:
          (json['essentialExpenses'] as num?)?.toDouble() ?? 3000.0,
      energy: (json['energy'] as num?)?.toInt() ?? 100,
      actionPoints: (json['actionPoints'] as num?)?.toInt() ?? 3,
      maxActionPoints: (json['maxActionPoints'] as num?)?.toInt() ?? 3,
      isBurnedOut: json['isBurnedOut'] as bool? ?? false,
      yearlyRealizedProfit:
          (json['yearlyRealizedProfit'] as num?)?.toDouble() ?? 0.0,
      totalTaxPaid: (json['totalTaxPaid'] as num?)?.toDouble() ?? 0.0,
      investmentLoanAnnualRate:
          (json['investmentLoanAnnualRate'] as num?)?.toDouble() ?? 0.06,
      holdings: holdings,
      futuresPositions: futures,
      loans: loans,
      status: GameStatus.fromJson(json['status'] as String?),
      gameOverReason:
          GameOverReason.fromJson(json['gameOverReason'] as String?),
      currentMacroEvent:
          macroJson != null ? GameEvent.fromJson(macroJson) : null,
      pendingLifeEvent:
          pendingJson != null ? GameEvent.fromJson(pendingJson) : null,
      lastEvent:
          lastEventJson != null ? GameEvent.fromJson(lastEventJson) : null,
      lastQuarterSummary:
          summaryJson != null ? QuarterSummary.fromJson(summaryJson) : null,
    );
  }
}
