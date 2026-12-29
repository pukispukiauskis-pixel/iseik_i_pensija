import 'package:material_ui/material_ui.dart';

import '../../engine/game_controller.dart';
import '../../models/player_action.dart';
import '../app_theme.dart';

/// Card presenting the 4 quarterly player activities and remaining action points.
class ActionsCard extends StatelessWidget {
  const ActionsCard({
    super.key,
    required this.controller,
  });

  final GameController controller;

  @override
  Widget build(BuildContext context) {
    final player = controller.player;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.flash_on_rounded,
                  color: AppColors.accent,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Veiksmai šiame ketvirtyje: ${player.actionPoints} / ${player.maxActionPoints}',
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                if (player.isBurnedOut)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppColors.loss.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: AppColors.loss.withValues(alpha: 0.65),
                      ),
                    ),
                    child: const Text(
                      'Perdegimas (1/3)',
                      style: TextStyle(
                        color: AppColors.loss,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            for (var i = 0; i < PlayerActionType.values.length; i++) ...[
              _ActionTileButton(
                actionType: PlayerActionType.values[i],
                enabled:
                    controller.canPerformPlayerAction(PlayerActionType.values[i]),
                onTap: () {
                  final err = controller
                      .performPlayerAction(PlayerActionType.values[i]);
                  if (err != null) {
                    ScaffoldMessenger.of(context)
                        .showSnackBar(SnackBar(content: Text(err)));
                  }
                },
              ),
              if (i < PlayerActionType.values.length - 1)
                const SizedBox(height: 8),
            ],
          ],
        ),
      ),
    );
  }
}

class _ActionTileButton extends StatelessWidget {
  const _ActionTileButton({
    required this.actionType,
    required this.enabled,
    required this.onTap,
  });

  final PlayerActionType actionType;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final def = actionType.definition;
    final accentColor = _colorForAction(actionType);
    final icon = _iconForAction(actionType);

    return Opacity(
      opacity: enabled ? 1.0 : 0.42,
      child: Material(
        color: AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: enabled
                    ? accentColor.withValues(alpha: 0.45)
                    : AppColors.border,
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(icon, size: 18, color: accentColor),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        def.title,
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        def.impactSummary,
                        style: TextStyle(
                          color: accentColor,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                const Text(
                  '-1 v.t.',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Color _colorForAction(PlayerActionType type) {
    switch (type) {
      case PlayerActionType.freelance:
        return AppColors.profit;
      case PlayerActionType.upskill:
        return AppColors.purple;
      case PlayerActionType.vacation:
        return AppColors.accent;
      case PlayerActionType.weekendRest:
        return AppColors.profit;
    }
  }

  IconData _iconForAction(PlayerActionType type) {
    switch (type) {
      case PlayerActionType.freelance:
        return Icons.work_outline_rounded;
      case PlayerActionType.upskill:
        return Icons.school_rounded;
      case PlayerActionType.vacation:
        return Icons.beach_access_rounded;
      case PlayerActionType.weekendRest:
        return Icons.weekend_rounded;
    }
  }
}
