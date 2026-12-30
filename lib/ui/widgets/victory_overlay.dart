import 'package:material_ui/material_ui.dart';

import '../../engine/game_controller.dart';
import '../../models/player_state.dart';
import '../app_theme.dart';
import '../formatters.dart';
import 'cyber_avatar.dart';

/// Special futuristic Victory / Retirement (or Game Over) overlay displaying full statistics.
class VictoryOverlay extends StatelessWidget {
  const VictoryOverlay({
    super.key,
    required this.controller,
    required this.onStartNewLife,
  });

  final GameController controller;
  final VoidCallback onStartNewLife;

  @override
  Widget build(BuildContext context) {
    final player = controller.player;
    final isWin = player.status == GameStatus.won;
    final accent = isWin ? AppColors.profit : AppColors.loss;

    return Positioned.fill(
      child: Container(
        color: const Color(0xD9050811),
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: accent, width: 2),
                  boxShadow: [
                    BoxShadow(
                      color: accent.withValues(alpha: 0.35),
                      blurRadius: 32,
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CyberAvatar(
                      style: player.profile.avatarStyle,
                      size: 64,
                      label: player.profile.playerName,
                      pulse: 1.0,
                    ),
                    const SizedBox(height: 14),
                    Icon(
                      isWin
                          ? Icons.emoji_events_rounded
                          : Icons.warning_amber_rounded,
                      color: accent,
                      size: 44,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      isWin
                          ? 'FINANSINĖ LAISVĖ PASIEKTA!'
                          : 'ŽAIDIMAS BAIGTAS',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: accent,
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.6,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      player.gameOverReason.descriptionLt,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 14,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceElevated,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        children: [
                          _SummaryRow(
                            label: 'Pasiekimo laikas',
                            value:
                                'Metai ${player.currentYear} / 10 • ${player.seasonNameLt} (Q${player.quarterInYear})',
                          ),
                          const Divider(height: 14),
                          _SummaryRow(
                            label: 'Pasyvios pajamos / ketv.',
                            value: Formatters.eur(
                              controller.quarterlyPassiveIncome,
                            ),
                            valueColor: AppColors.profit,
                          ),
                          const SizedBox(height: 6),
                          _SummaryRow(
                            label: 'Visos ketvirčio išlaidos',
                            value: Formatters.eur(
                              controller.totalQuarterlyExpenses,
                            ),
                            valueColor: AppColors.warning,
                          ),
                          const SizedBox(height: 6),
                          _SummaryRow(
                            label: 'Grynoji vertė (Net Worth)',
                            value: Formatters.eur(controller.netWorth),
                            valueColor: AppColors.accent,
                          ),
                          const SizedBox(height: 6),
                          _SummaryRow(
                            label: 'Valdomi NT / verslo pastatai',
                            value:
                                '${player.ownedPropertyIds.length} / ${controller.cityProperties.length}',
                          ),
                          const SizedBox(height: 6),
                          _SummaryRow(
                            label: 'Sumokėta pelno mokesčių',
                            value: Formatters.eur(player.totalTaxPaid),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: FilledButton.icon(
                        onPressed: onStartNewLife,
                        style: FilledButton.styleFrom(
                          backgroundColor: accent,
                          foregroundColor: isWin
                              ? const Color(0xFF04140B)
                              : Colors.white,
                        ),
                        icon: const Icon(Icons.replay_rounded),
                        label: const Text(
                          'Pradėti naują gyvenimą mieste',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.valueColor = AppColors.textPrimary,
  });

  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          value,
          style: TextStyle(
            color: valueColor,
            fontSize: 13,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}
