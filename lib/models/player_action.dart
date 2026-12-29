/// Available quarterly player activities consuming 1 action point each.
enum PlayerActionType {
  freelance,
  upskill,
  vacation,
  weekendRest;

  /// Returns the static definition containing Lithuanian labels and financial/energy impacts.
  PlayerActionDefinition get definition {
    switch (this) {
      case PlayerActionType.freelance:
        return const PlayerActionDefinition(
          type: PlayerActionType.freelance,
          title: 'Papildomas darbas (Freelance)',
          impactSummary: '+1 000 € | -20% Energ.',
          cashDelta: 1000.0,
          energyDelta: -20,
          salaryDelta: 0.0,
        );
      case PlayerActionType.upskill:
        return const PlayerActionDefinition(
          type: PlayerActionType.upskill,
          title: 'Kvalifikacijos kėlimas',
          impactSummary: '-1 000 € | -15% Energ. | +350 €/ketv.',
          cashDelta: -1000.0,
          energyDelta: -15,
          salaryDelta: 350.0,
        );
      case PlayerActionType.vacation:
        return const PlayerActionDefinition(
          type: PlayerActionType.vacation,
          title: 'Atostogos / Kokybiškas poilsis',
          impactSummary: '-400 € | +35% Energ.',
          cashDelta: -400.0,
          energyDelta: 35,
          salaryDelta: 0.0,
        );
      case PlayerActionType.weekendRest:
        return const PlayerActionDefinition(
          type: PlayerActionType.weekendRest,
          title: 'Laisvas savaitgalis',
          impactSummary: '0 € | +15% Energ.',
          cashDelta: 0.0,
          energyDelta: 15,
          salaryDelta: 0.0,
        );
    }
  }
}

/// Immutable specification for a single player activity.
class PlayerActionDefinition {
  const PlayerActionDefinition({
    required this.type,
    required this.title,
    required this.impactSummary,
    required this.cashDelta,
    required this.energyDelta,
    required this.salaryDelta,
    this.actionPointCost = 1,
  });

  final PlayerActionType type;

  /// Lithuanian title shown on the action button.
  final String title;

  /// Compact Lithuanian impact breakdown shown below the title.
  final String impactSummary;

  /// Immediate cash gain or cost in EUR.
  final double cashDelta;

  /// Immediate energy delta (clamped 0..100).
  final int energyDelta;

  /// Permanent increase to quarterly salary in EUR.
  final double salaryDelta;

  /// Action point cost (default 1).
  final int actionPointCost;

  /// Upfront cash required to execute this action (0 if it does not cost money).
  double get requiredCash => cashDelta < 0 ? -cashDelta : 0.0;
}
