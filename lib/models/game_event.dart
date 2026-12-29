import 'market_phase.dart';

/// Distinguishes between macroeconomic market news cards and personal life event cards.
enum EventType {
  macro,
  life;

  String toJson() => name;

  static EventType fromJson(String? value) {
    return EventType.values.firstWhere(
      (type) => type.name == value,
      orElse: () => EventType.life,
    );
  }
}

/// Represents a selectable decision option on an interactive Life Event card.
class EventChoice {
  const EventChoice({
    required this.id,
    required this.label,
    this.cashDelta = 0.0,
    this.salaryDelta = 0.0,
    this.expensesDelta = 0.0,
    this.energyDelta = 0,
  });

  final String id;

  /// Lithuanian button label including clear numeric consequences.
  final String label;

  /// Immediate one-time cash delta in EUR.
  final double cashDelta;

  /// Permanent change to quarterly salary in EUR.
  final double salaryDelta;

  /// Permanent change to quarterly essential expenses in EUR.
  final double expensesDelta;

  /// Immediate change to player energy (clamped 0..100).
  final int energyDelta;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'label': label,
      'cashDelta': cashDelta,
      'salaryDelta': salaryDelta,
      'expensesDelta': expensesDelta,
      'energyDelta': energyDelta,
    };
  }

  factory EventChoice.fromJson(Map<String, dynamic> json) {
    return EventChoice(
      id: json['id'] as String,
      label: json['label'] as String,
      cashDelta: (json['cashDelta'] as num?)?.toDouble() ?? 0.0,
      salaryDelta: (json['salaryDelta'] as num?)?.toDouble() ?? 0.0,
      expensesDelta: (json['expensesDelta'] as num?)?.toDouble() ?? 0.0,
      energyDelta: (json['energyDelta'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Represents either a Macro event card (applied at the start of a quarter)
/// or a Life event card (drawn after quarterly cashflow, simple or choice-based).
class GameEvent {
  const GameEvent({
    required this.id,
    required this.title,
    required this.description,
    required this.type,
    this.assetPriceModifiers = const <String, double>{},
    this.loanRateDelta = 0.0,
    this.forcedPhase,
    this.cashDelta = 0.0,
    this.salaryDelta = 0.0,
    this.expensesDelta = 0.0,
    this.energyDelta = 0,
    this.choices = const <EventChoice>[],
  });

  final String id;

  /// Lithuanian event title shown in the UI.
  final String title;

  /// Lithuanian event description explaining the context and impact.
  final String description;

  /// Whether this card is a Macro news card or a Life event card.
  final EventType type;

  /// Asset price percentage modifiers keyed by asset ID (or `'*'` for all assets).
  /// Example: `{'btc': 0.25}` applies +25% to Bitcoin; `{'sp500_etf': -0.05}` applies -5%.
  final Map<String, double> assetPriceModifiers;

  /// Delta applied to the variable investment loan annual interest rate (e.g., +0.02 = +2%).
  final double loanRateDelta;

  /// Optional market phase override triggered by this macro event.
  final MarketPhase? forcedPhase;

  /// Immediate cash impact in EUR for simple (non-choice) life events.
  final double cashDelta;

  /// Permanent quarterly salary delta in EUR for simple life events.
  final double salaryDelta;

  /// Permanent quarterly essential expenses delta in EUR for simple life events.
  final double expensesDelta;

  /// Energy delta clamped to 0..100 for simple life events.
  final int energyDelta;

  /// Decision buttons for choice-based Life Event cards (empty for simple events).
  final List<EventChoice> choices;

  /// Returns true when the player must pick between multiple options.
  bool get isChoiceCard => choices.isNotEmpty;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'title': title,
      'description': description,
      'type': type.toJson(),
      'assetPriceModifiers': assetPriceModifiers,
      'loanRateDelta': loanRateDelta,
      'forcedPhase': forcedPhase?.toJson(),
      'cashDelta': cashDelta,
      'salaryDelta': salaryDelta,
      'expensesDelta': expensesDelta,
      'energyDelta': energyDelta,
      'choices': choices.map((c) => c.toJson()).toList(growable: false),
    };
  }

  factory GameEvent.fromJson(Map<String, dynamic> json) {
    final rawModifiers =
        json['assetPriceModifiers'] as Map<String, dynamic>? ??
            const <String, dynamic>{};
    final modifiers = rawModifiers.map(
      (key, value) => MapEntry(key, (value as num).toDouble()),
    );
    final rawChoices = json['choices'] as List<dynamic>? ?? const <dynamic>[];
    final forcedPhaseStr = json['forcedPhase'] as String?;

    return GameEvent(
      id: json['id'] as String,
      title: json['title'] as String,
      description: json['description'] as String,
      type: EventType.fromJson(json['type'] as String?),
      assetPriceModifiers: modifiers,
      loanRateDelta: (json['loanRateDelta'] as num?)?.toDouble() ?? 0.0,
      forcedPhase:
          forcedPhaseStr != null ? MarketPhase.fromJson(forcedPhaseStr) : null,
      cashDelta: (json['cashDelta'] as num?)?.toDouble() ?? 0.0,
      salaryDelta: (json['salaryDelta'] as num?)?.toDouble() ?? 0.0,
      expensesDelta: (json['expensesDelta'] as num?)?.toDouble() ?? 0.0,
      energyDelta: (json['energyDelta'] as num?)?.toInt() ?? 0,
      choices: rawChoices
          .map((item) => EventChoice.fromJson(item as Map<String, dynamic>))
          .toList(growable: false),
    );
  }
}
