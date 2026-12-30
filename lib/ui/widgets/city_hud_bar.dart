import 'package:material_ui/material_ui.dart';

import '../../engine/game_controller.dart';
import '../app_theme.dart';
import '../formatters.dart';

/// Compact futuristic HUD bar pinned at the top of the 2D City Game Screen.
class CityHudBar extends StatelessWidget {
  const CityHudBar({
    super.key,
    required this.controller,
    required this.onRequestNewGame,
  });

  final GameController controller;
  final VoidCallback onRequestNewGame;

  @override
  Widget build(BuildContext context) {
    final player = controller.player;
    final phase = controller.marketPhase;
    final phaseColor = AppColors.phaseColor(phase);
    final passiveIncome = controller.quarterlyPassiveIncome;
    final totalExpenses = controller.totalQuarterlyExpenses;
    final freedomPct = (controller.freedomRatio * 100.0).clamp(0.0, 999.0);
    final isBurnoutRisk = player.isBurnoutRisk;

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _MiniHudChip(
                      icon: Icons.calendar_month_rounded,
                      text:
                          'Metai ${player.currentYear} / 10 • ${player.seasonNameLt} (Q${player.quarterInYear})',
                      color: AppColors.textPrimary,
                    ),
                    _MiniHudChip(
                      icon: Icons.account_balance_wallet_rounded,
                      text: Formatters.eur(player.cash, decimals: 0),
                      color:
                          player.cash >= 0 ? AppColors.profit : AppColors.loss,
                    ),
                    _MiniHudChip(
                      icon: isBurnoutRisk
                          ? Icons.warning_amber_rounded
                          : Icons.bolt_rounded,
                      text: isBurnoutRisk
                          ? '${player.energy}% Perdegimo rizika'
                          : 'Energija: ${player.energy}%',
                      color: isBurnoutRisk
                          ? AppColors.loss
                          : (player.energy >= 40
                              ? AppColors.accent
                              : AppColors.warning),
                      highlighted: isBurnoutRisk,
                    ),
                    _MiniHudChip(
                      icon: Icons.flash_on_rounded,
                      text:
                          'Veiksmai: ${player.actionPoints} / ${player.maxActionPoints}',
                      color: player.isBurnedOut
                          ? AppColors.loss
                          : AppColors.textPrimary,
                    ),
                    _MiniHudChip(
                      icon: Icons.show_chart_rounded,
                      text: phase.displayNameLt,
                      color: phaseColor,
                      highlighted: true,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              IconButton(
                tooltip: 'Naujas žaidimas',
                onPressed: onRequestNewGame,
                icon: const Icon(
                  Icons.refresh_rounded,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Laisvės progresas (Pasyvios / Išlaidos)',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${Formatters.eur(passiveIncome, decimals: 0)} / ${Formatters.eur(totalExpenses, decimals: 0)} (${freedomPct.toStringAsFixed(1)}%)',
                style: TextStyle(
                  color: controller.freedomRatio >= 1.0
                      ? AppColors.profit
                      : AppColors.accent,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: controller.freedomProgress,
              minHeight: 8,
              backgroundColor: AppColors.surfaceElevated,
              valueColor: AlwaysStoppedAnimation<Color>(
                controller.freedomRatio >= 1.0
                    ? AppColors.profit
                    : AppColors.accent,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniHudChip extends StatelessWidget {
  const _MiniHudChip({
    required this.icon,
    required this.text,
    required this.color,
    this.highlighted = false,
  });

  final IconData icon;
  final String text;
  final Color color;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: highlighted
            ? color.withValues(alpha: 0.16)
            : AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(
          color: highlighted ? color.withValues(alpha: 0.7) : AppColors.border,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              text,
              style: TextStyle(
                color: color,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
