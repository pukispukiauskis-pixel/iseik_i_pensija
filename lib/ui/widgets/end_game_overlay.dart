import 'package:material_ui/material_ui.dart';

import '../../models/game_state.dart';
import '../app_theme.dart';
import '../formatters.dart';

/// End-of-session overlay showing LIQUIDATION, TIME UP, or MILLIONAIRE victory.
class EndGameOverlay extends StatelessWidget {
  const EndGameOverlay({
    super.key,
    required this.state,
    required this.onPlayAgain,
  });

  final GameState state;
  final VoidCallback onPlayAgain;

  @override
  Widget build(BuildContext context) {
    final (title, subtitle, accent, icon) = switch (state.phase) {
      GamePhase.won => (
          'MILIJONIERIUS! 🏆',
          'Pasiekei 1 000 000 € tikslą ir suvaldei Kripto Bangą!',
          AppColors.gold,
          Icons.emoji_events_rounded,
        ),
      GamePhase.liquidated => (
          'LIKVIDACIJA 💀',
          'Svertinė pozicija pasiekė -100% nuostolį – balansas sudegė iki 0 €.',
          AppColors.loss,
          Icons.dangerous_rounded,
        ),
      GamePhase.timeUp || GamePhase.playing => (
          'LAIKAS BAIGĖSI ⏱️',
          state.newRecordAchieved
              ? '3 minutės baigėsi – pasiekei NAUJĄ REKORDĄ!'
              : '3 minučių prekybos sesija baigta. Pabandyk pagerinti rekordą!',
          AppColors.cyan,
          Icons.timer_off_rounded,
        ),
    };

    return Positioned.fill(
      child: Container(
        color: const Color(0xE604060D),
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: accent, width: 2.0),
                  boxShadow: [
                    BoxShadow(
                      color: accent.withValues(alpha: 0.35),
                      blurRadius: 30,
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, color: accent, size: 52),
                    const SizedBox(height: 12),
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: accent,
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      subtitle,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 13.5,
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
                          _RowMetric(
                            label: 'Galutinis balansas',
                            value: Formatters.eur(state.balance),
                            valueColor: state.balance > 0
                                ? AppColors.profit
                                : AppColors.loss,
                          ),
                          const SizedBox(height: 8),
                          _RowMetric(
                            label: 'Geriausias rekordas',
                            value: Formatters.eur(state.bestBalance),
                            valueColor: AppColors.gold,
                          ),
                          const SizedBox(height: 8),
                          _RowMetric(
                            label: 'Atlikta sandorių',
                            value: '${state.tradesCount}',
                          ),
                        ],
                      ),
                    ),
                    if (state.newRecordAchieved) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.gold.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.gold),
                        ),
                        child: const Text(
                          '★ NAUJAS ASMENINIS REKORDAS! ★',
                          style: TextStyle(
                            color: AppColors.gold,
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: FilledButton.icon(
                        onPressed: onPlayAgain,
                        style: FilledButton.styleFrom(
                          backgroundColor: accent,
                          foregroundColor: accent == AppColors.loss
                              ? Colors.white
                              : const Color(0xFF04101A),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: const Icon(Icons.replay_rounded),
                        label: const Text(
                          'ŽAISTI IŠ NAUJO',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.6,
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

class _RowMetric extends StatelessWidget {
  const _RowMetric({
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
            style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            color: valueColor,
            fontSize: 15,
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    );
  }
}
