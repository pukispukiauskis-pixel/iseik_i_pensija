/// Investment risk profile guiding how an AI opponent grows quarterly passive income.
enum AiRiskProfile {
  cryptoAggressive,
  etfSteady;

  String toJson() => name;

  static AiRiskProfile fromJson(String? value) {
    return AiRiskProfile.values.firstWhere(
      (profile) => profile.name == value,
      orElse: () => AiRiskProfile.etfSteady,
    );
  }
}

/// Represents an AI competitor racing around the 16-tile board toward financial freedom.
class AiOpponent {
  const AiOpponent({
    required this.id,
    required this.name,
    required this.strategyLabel,
    required this.tokenLetter,
    required this.riskProfile,
    required this.colorHex,
    this.boardPosition = 0,
    this.lastDiceRoll = 0,
    this.passiveIncome = 0.0,
    this.targetExpenses = 3000.0,
    this.completedQuarters = 0,
  });

  final String id;

  /// Lithuanian rival name shown on the board and leaderboard (e.g., "Saulius (Kripto)").
  final String name;

  /// Short Lithuanian strategy subtitle.
  final String strategyLabel;

  /// Single character rendered on the opponent's neon board token.
  final String tokenLetter;

  final AiRiskProfile riskProfile;
  final int colorHex;

  /// Current tile index (0..15) on the 16-tile board.
  final int boardPosition;

  /// Most recent dice roll (1..6).
  final int lastDiceRoll;

  /// Quarterly passive income accumulated by this AI rival in EUR.
  final double passiveIncome;

  /// Quarterly expense target this AI rival must exceed to achieve financial freedom.
  final double targetExpenses;

  /// Number of laps (quarters) completed around the board.
  final int completedQuarters;

  /// Uncapped ratio of AI passive income to target expenses.
  double get freedomRatio =>
      targetExpenses > 0 ? passiveIncome / targetExpenses : 1.0;

  /// Clamped 0.0..1.0 retirement progress bar value.
  double get freedomProgress => freedomRatio.clamp(0.0, 1.0);

  /// Whether this AI rival has achieved financial freedom.
  bool get hasRetired => passiveIncome >= targetExpenses;

  AiOpponent copyWith({
    String? id,
    String? name,
    String? strategyLabel,
    String? tokenLetter,
    AiRiskProfile? riskProfile,
    int? colorHex,
    int? boardPosition,
    int? lastDiceRoll,
    double? passiveIncome,
    double? targetExpenses,
    int? completedQuarters,
  }) {
    return AiOpponent(
      id: id ?? this.id,
      name: name ?? this.name,
      strategyLabel: strategyLabel ?? this.strategyLabel,
      tokenLetter: tokenLetter ?? this.tokenLetter,
      riskProfile: riskProfile ?? this.riskProfile,
      colorHex: colorHex ?? this.colorHex,
      boardPosition: boardPosition ?? this.boardPosition,
      lastDiceRoll: lastDiceRoll ?? this.lastDiceRoll,
      passiveIncome: passiveIncome ?? this.passiveIncome,
      targetExpenses: targetExpenses ?? this.targetExpenses,
      completedQuarters: completedQuarters ?? this.completedQuarters,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'name': name,
      'strategyLabel': strategyLabel,
      'tokenLetter': tokenLetter,
      'riskProfile': riskProfile.toJson(),
      'colorHex': colorHex,
      'boardPosition': boardPosition,
      'lastDiceRoll': lastDiceRoll,
      'passiveIncome': passiveIncome,
      'targetExpenses': targetExpenses,
      'completedQuarters': completedQuarters,
    };
  }

  factory AiOpponent.fromJson(Map<String, dynamic> json) {
    return AiOpponent(
      id: json['id'] as String,
      name: json['name'] as String,
      strategyLabel: (json['strategyLabel'] as String?) ?? '',
      tokenLetter: (json['tokenLetter'] as String?) ?? 'A',
      riskProfile: AiRiskProfile.fromJson(json['riskProfile'] as String?),
      colorHex: (json['colorHex'] as num?)?.toInt() ?? 0xFFFB923C,
      boardPosition: (json['boardPosition'] as num?)?.toInt() ?? 0,
      lastDiceRoll: (json['lastDiceRoll'] as num?)?.toInt() ?? 0,
      passiveIncome: (json['passiveIncome'] as num?)?.toDouble() ?? 0.0,
      targetExpenses: (json['targetExpenses'] as num?)?.toDouble() ?? 3000.0,
      completedQuarters: (json['completedQuarters'] as num?)?.toInt() ?? 0,
    );
  }
}
