import 'package:material_ui/material_ui.dart';

import '../../engine/game_controller.dart';
import '../app_theme.dart';
import '../formatters.dart';
import 'actions_card.dart';

/// Tab 3 view combining quarterly player actions (ActionsCard) and the
/// live Financial Freedom Race leaderboard comparing the player with the 2 AI rivals.
class RivalsPanel extends StatelessWidget {
  const RivalsPanel({
    super.key,
    required this.controller,
  });

  final GameController controller;

  @override
  Widget build(BuildContext context) {
    final player = controller.player;
    final tiles = controller.boardTiles;

    final entries = <_RaceEntry>[
      _RaceEntry(
        name: '${player.profile.playerName} (Tu)',
        subtitle: 'Tavo finansinė strategija',
        color: Color(player.profile.avatarStyle.colorHex),
        passiveIncome: controller.quarterlyPassiveIncome,
        targetExpenses: controller.totalQuarterlyExpenses,
        freedomRatio: controller.freedomRatio,
        tileName: tiles[player.boardPosition % tiles.length].title,
        lastRoll: player.lastDiceRoll,
        isPlayer: true,
      ),
      for (final ai in player.aiOpponents)
        _RaceEntry(
          name: ai.name,
          subtitle: ai.strategyLabel,
          color: Color(ai.colorHex),
          passiveIncome: ai.passiveIncome,
          targetExpenses: ai.targetExpenses,
          freedomRatio: ai.freedomRatio,
          tileName: tiles[ai.boardPosition % tiles.length].title,
          lastRoll: ai.lastDiceRoll,
          isPlayer: false,
        ),
    ]..sort((a, b) => b.freedomRatio.compareTo(a.freedomRatio));

    return SingleChildScrollView(
      padding: const EdgeInsets.all(14),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 900;
          final leaderboard = _LeaderboardCard(entries: entries);

          if (isWide) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: ActionsCard(controller: controller)),
                const SizedBox(width: 16),
                Expanded(child: leaderboard),
              ],
            );
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ActionsCard(controller: controller),
              const SizedBox(height: 16),
              leaderboard,
            ],
          );
        },
      ),
    );
  }
}

class _RaceEntry {
  const _RaceEntry({
    required this.name,
    required this.subtitle,
    required this.color,
    required this.passiveIncome,
    required this.targetExpenses,
    required this.freedomRatio,
    required this.tileName,
    required this.lastRoll,
    required this.isPlayer,
  });

  final String name;
  final String subtitle;
  final Color color;
  final double passiveIncome;
  final double targetExpenses;
  final double freedomRatio;
  final String tileName;
  final int lastRoll;
  final bool isPlayer;
}

class _LeaderboardCard extends StatelessWidget {
  const _LeaderboardCard({required this.entries});

  final List<_RaceEntry> entries;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: const [
                Icon(Icons.emoji_events_rounded,
                    color: AppColors.warning, size: 20),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Lenktynės dėl finansinės laisvės',
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            for (var i = 0; i < entries.length; i++) ...[
              _RivalRow(rank: i + 1, entry: entries[i]),
              if (i < entries.length - 1) const SizedBox(height: 10),
            ],
          ],
        ),
      ),
    );
  }
}

class _RivalRow extends StatelessWidget {
  const _RivalRow({
    required this.rank,
    required this.entry,
  });

  final int rank;
  final _RaceEntry entry;

  @override
  Widget build(BuildContext context) {
    final pct = (entry.freedomRatio * 100.0).clamp(0.0, 999.0);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: entry.isPlayer
            ? entry.color.withValues(alpha: 0.12)
            : AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: entry.isPlayer
              ? entry.color.withValues(alpha: 0.75)
              : AppColors.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: entry.color,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Text(
                  '#$rank',
                  style: const TextStyle(
                    color: Color(0xFF04101A),
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.name,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      entry.subtitle,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                '${pct.toStringAsFixed(1)}%',
                style: TextStyle(
                  color: entry.color,
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: entry.freedomRatio.clamp(0.0, 1.0),
              minHeight: 7,
              backgroundColor: AppColors.background,
              valueColor: AlwaysStoppedAnimation<Color>(entry.color),
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 12,
            runSpacing: 2,
            children: [
              Text(
                'Pasyvios: ${Formatters.eur(entry.passiveIncome, decimals: 0)} / ${Formatters.eur(entry.targetExpenses, decimals: 0)}',
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 11.5,
                ),
              ),
              Text(
                'Langelis: ${entry.tileName}',
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 11.5,
                ),
              ),
              if (entry.lastRoll > 0)
                Text(
                  'Kauliukas: ${entry.lastRoll}',
                  style: TextStyle(
                    color: entry.color,
                    fontSize: 11.5,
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
