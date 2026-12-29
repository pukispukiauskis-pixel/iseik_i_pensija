import 'package:material_ui/material_ui.dart';

import '../../engine/game_controller.dart';
import '../app_theme.dart';
import '../formatters.dart';

/// Top HUD bar showing game clock, market phase, cash, energy (with burnout risk alert),
/// action points, and retirement freedom bar.
class HudHeader extends StatelessWidget {
  const HudHeader({
    super.key,
    required this.controller,
  });

  final GameController controller;

  @override
  Widget build(BuildContext context) {
    final player = controller.player;
    final phase = controller.marketPhase;
    final phaseColor = AppColors.phaseColor(phase);
    final passiveIncome = controller.quarterlyPassiveIncome;
    final totalExpenses = controller.totalQuarterlyExpenses;
    final loanInterest = controller.quarterlyLoanInterest;
    final freedomPct = (controller.freedomRatio * 100.0).clamp(0.0, 999.0);
    final isBurnoutRisk = player.isBurnoutRisk;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 10,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _HudPill(
                  icon: Icons.calendar_today_rounded,
                  label: 'Laikas',
                  value:
                      'Metai ${player.currentYear} • Q${player.quarterInYear} (${player.currentQuarter}/${player.maxQuarters})',
                  valueColor: AppColors.textPrimary,
                ),
                _HudPill(
                  icon: Icons.account_balance_wallet_rounded,
                  label: 'Grynieji',
                  value: Formatters.eur(player.cash),
                  valueColor:
                      player.cash >= 0 ? AppColors.profit : AppColors.loss,
                ),
                _EnergyHudPill(
                  energy: player.energy,
                  isBurnoutRisk: isBurnoutRisk,
                ),
                _HudPill(
                  icon: Icons.flash_on_rounded,
                  label: 'Veiksmai',
                  value: '${player.actionPoints}/${player.maxActionPoints}',
                  valueColor: player.isBurnedOut
                      ? AppColors.loss
                      : (player.actionPoints > 0
                          ? AppColors.textPrimary
                          : AppColors.warning),
                ),
                _HudPill(
                  icon: Icons.pie_chart_rounded,
                  label: 'Grynoji vertė',
                  value: Formatters.eur(controller.netWorth),
                  valueColor: AppColors.textPrimary,
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: phaseColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: phaseColor.withValues(alpha: 0.6)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.show_chart_rounded,
                          size: 16, color: phaseColor),
                      const SizedBox(width: 6),
                      Text(
                        'Rinka: ${phase.displayNameLt}',
                        style: TextStyle(
                          color: phaseColor,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Expanded(
                  child: Text(
                    'Finansinės laisvės progresas (Pasyvios / Visos išlaidos)',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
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
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: controller.freedomProgress,
                minHeight: 10,
                backgroundColor: AppColors.surfaceElevated,
                valueColor: AlwaysStoppedAnimation<Color>(
                  controller.freedomRatio >= 1.0
                      ? AppColors.profit
                      : AppColors.accent,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 16,
              runSpacing: 4,
              children: [
                Text(
                  'Atlyginimas: +${Formatters.eur(player.quarterlySalary, decimals: 0)} / ketv.',
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
                Text(
                  'Būtinosios išlaidos: -${Formatters.eur(player.essentialExpenses, decimals: 0)} / ketv.',
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
                if (loanInterest > 0)
                  Text(
                    'Paskolų palūkanos: -${Formatters.eur(loanInterest)} / ketv.',
                    style: const TextStyle(
                      color: AppColors.warning,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                Text(
                  'Metų realizuotas pelnas: ${Formatters.eur(player.yearlyRealizedProfit, showSign: true)}',
                  style: TextStyle(
                    color: player.yearlyRealizedProfit >= 0
                        ? AppColors.textSecondary
                        : AppColors.loss,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _EnergyHudPill extends StatelessWidget {
  const _EnergyHudPill({
    required this.energy,
    required this.isBurnoutRisk,
  });

  final int energy;
  final bool isBurnoutRisk;

  @override
  Widget build(BuildContext context) {
    final color = isBurnoutRisk
        ? AppColors.loss
        : (energy >= 40 ? AppColors.accent : AppColors.warning);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: isBurnoutRisk
            ? AppColors.loss.withValues(alpha: 0.16)
            : AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isBurnoutRisk ? AppColors.loss : AppColors.border,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isBurnoutRisk
                ? Icons.warning_amber_rounded
                : Icons.bolt_rounded,
            size: 16,
            color: isBurnoutRisk ? AppColors.loss : AppColors.textSecondary,
          ),
          const SizedBox(width: 6),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                isBurnoutRisk ? 'Perdegimo rizika' : 'Energija',
                style: TextStyle(
                  color: isBurnoutRisk
                      ? AppColors.loss
                      : AppColors.textSecondary,
                  fontSize: 10,
                  fontWeight:
                      isBurnoutRisk ? FontWeight.w800 : FontWeight.w400,
                ),
              ),
              Text(
                '$energy%',
                style: TextStyle(
                  color: color,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HudPill extends StatelessWidget {
  const _HudPill({
    required this.icon,
    required this.label,
    required this.value,
    required this.valueColor,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: AppColors.textSecondary),
          const SizedBox(width: 6),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 10,
                ),
              ),
              Text(
                value,
                style: TextStyle(
                  color: valueColor,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
