import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../engine/game_controller.dart';
import '../../models/models.dart';
import '../app_theme.dart';
import 'neon_dice.dart';

/// Futuristic 5x5 outer-perimeter board (16 neon tiles) with smoothly animated player & AI pawns
/// and an interactive 3x3 cyber center hub containing market phase, dice, and Roll button.
class BoardGrid extends StatelessWidget {
  const BoardGrid({
    super.key,
    required this.controller,
    required this.isRollingDice,
    required this.statusMessage,
    required this.onRollDice,
    required this.onTileTap,
  });

  final GameController controller;
  final bool isRollingDice;
  final String statusMessage;
  final VoidCallback onRollDice;
  final ValueChanged<BoardTile> onTileTap;

  @override
  Widget build(BuildContext context) {
    final tiles = controller.boardTiles;
    final player = controller.player;
    final phase = controller.marketPhase;
    final phaseColor = AppColors.phaseColor(phase);
    final playerColor = Color(player.profile.avatarStyle.colorHex);
    final canRoll = !player.isGameOver &&
        !player.hasPendingLifeEvent &&
        !isRollingDice;

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxSide = min(constraints.maxWidth, constraints.maxHeight);
        final boardSide = max(300.0, min(maxSide, 680.0));
        final cellSize = boardSide / 5.0;
        final isCompact = boardSide < 420.0;

        final playerTile = tiles[player.boardPosition % tiles.length];
        final pawnSize = isCompact ? 18.0 : 24.0;

        return Center(
          child: SizedBox(
            width: boardSide,
            height: boardSide,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                // Subtle cyber neon board backdrop
                Positioned.fill(
                  child: Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFF0A101C),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: phaseColor.withValues(alpha: 0.45),
                        width: 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: phaseColor.withValues(alpha: 0.14),
                          blurRadius: 24,
                        ),
                      ],
                    ),
                  ),
                ),

                // 16 perimeter neon tiles
                for (final tile in tiles)
                  Positioned(
                    left: tile.gridCol * cellSize + 3,
                    top: tile.gridRow * cellSize + 3,
                    width: cellSize - 6,
                    height: cellSize - 6,
                    child: _BoardTileCell(
                      tile: tile,
                      isPlayerHere: tile.index == player.boardPosition,
                      isCrisis: phase == MarketPhase.crisis,
                      isCompact: isCompact,
                      onTap: () => onTileTap(tile),
                    ),
                  ),

                // Inner 3x3 Center Hub
                Positioned(
                  left: cellSize + 6,
                  top: cellSize + 6,
                  width: cellSize * 3 - 12,
                  height: cellSize * 3 - 12,
                  child: Container(
                    padding: EdgeInsets.all(isCompact ? 8 : 14),
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: Alignment.center,
                        radius: 0.95,
                        colors: [
                          phaseColor.withValues(alpha: 0.16),
                          const Color(0xFF0C1322),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: phaseColor.withValues(alpha: 0.5),
                        width: 1.2,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        // Market Phase pill
                        Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: isCompact ? 7 : 10,
                            vertical: isCompact ? 3 : 5,
                          ),
                          decoration: BoxDecoration(
                            color: phaseColor.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: phaseColor.withValues(alpha: 0.7),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                _phaseIcon(phase),
                                size: isCompact ? 13 : 15,
                                color: phaseColor,
                              ),
                              const SizedBox(width: 5),
                              Flexible(
                                child: Text(
                                  phase.displayNameLt,
                                  style: TextStyle(
                                    color: phaseColor,
                                    fontSize: isCompact ? 10 : 12,
                                    fontWeight: FontWeight.w800,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),

                        // Animated procedural neon die
                        NeonDice(
                          value: player.lastDiceRoll == 0
                              ? 1
                              : player.lastDiceRoll,
                          accentColor: playerColor,
                          size: isCompact ? 42 : 60,
                          isRolling: isRollingDice,
                        ),

                        // Last move / tile status readout
                        Text(
                          statusMessage,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: isCompact ? 9.5 : 11.5,
                            height: 1.2,
                          ),
                        ),

                        // Primary glowing Roll Dice button
                        SizedBox(
                          width: double.infinity,
                          height: isCompact ? 34 : 44,
                          child: FilledButton.icon(
                            onPressed: canRoll ? onRollDice : null,
                            style: FilledButton.styleFrom(
                              backgroundColor: playerColor,
                              foregroundColor: const Color(0xFF04101A),
                              padding: EdgeInsets.symmetric(
                                horizontal: isCompact ? 6 : 12,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(11),
                              ),
                            ),
                            icon: Icon(
                              player.hasPendingLifeEvent
                                  ? Icons.lock_rounded
                                  : Icons.casino_rounded,
                              size: isCompact ? 15 : 18,
                            ),
                            label: Text(
                              player.hasPendingLifeEvent
                                  ? 'Išspręskite įvykį'
                                  : 'RIDENTI KAULIUKĄ',
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: isCompact ? 10 : 12.5,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.3,
                              ),
                            ),
                          ),
                        ),

                        // Compact pawn legend
                        Wrap(
                          spacing: isCompact ? 6 : 10,
                          runSpacing: 2,
                          alignment: WrapAlignment.center,
                          children: [
                            _PawnLegendDot(
                              color: playerColor,
                              label: player.profile.playerName,
                              isCompact: isCompact,
                            ),
                            for (final ai in player.aiOpponents)
                              _PawnLegendDot(
                                color: Color(ai.colorHex),
                                label: ai.name.split(' ').first,
                                isCompact: isCompact,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),

                // Smoothly moving AI opponent pawns (offset slightly within each cell)
                for (var i = 0; i < player.aiOpponents.length; i++)
                  _buildAnimatedPawn(
                    tile: tiles[player.aiOpponents[i].boardPosition % tiles.length],
                    cellSize: cellSize,
                    pawnSize: pawnSize * 0.86,
                    offsetX: i == 0 ? 0.24 : 0.76,
                    offsetY: 0.78,
                    color: Color(player.aiOpponents[i].colorHex),
                    letter: player.aiOpponents[i].tokenLetter,
                    isPlayer: false,
                  ),

                // Smoothly moving glowing Player pawn (front & centered upper-right)
                _buildAnimatedPawn(
                  tile: playerTile,
                  cellSize: cellSize,
                  pawnSize: pawnSize,
                  offsetX: 0.50,
                  offsetY: 0.25,
                  color: playerColor,
                  letter: player.profile.playerName.isNotEmpty
                      ? player.profile.playerName.substring(0, 1).toUpperCase()
                      : 'Ž',
                  isPlayer: true,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildAnimatedPawn({
    required BoardTile tile,
    required double cellSize,
    required double pawnSize,
    required double offsetX,
    required double offsetY,
    required Color color,
    required String letter,
    required bool isPlayer,
  }) {
    final left = tile.gridCol * cellSize + cellSize * offsetX - pawnSize / 2;
    final top = tile.gridRow * cellSize + cellSize * offsetY - pawnSize / 2;

    return AnimatedPositioned(
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeInOutCubic,
      left: left,
      top: top,
      width: pawnSize,
      height: pawnSize,
      child: IgnorePointer(
        child: Container(
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(
              color: isPlayer ? Colors.white : const Color(0xFF070C17),
              width: isPlayer ? 2.2 : 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: isPlayer ? 0.85 : 0.55),
                blurRadius: isPlayer ? 10 : 6,
                spreadRadius: isPlayer ? 1 : 0,
              ),
            ],
          ),
          alignment: Alignment.center,
          child: Text(
            letter,
            style: TextStyle(
              color: const Color(0xFF04101A),
              fontSize: pawnSize * 0.52,
              fontWeight: FontWeight.w900,
              height: 1.0,
            ),
          ),
        ),
      ),
    );
  }

  IconData _phaseIcon(MarketPhase phase) {
    switch (phase) {
      case MarketPhase.bull:
        return Icons.trending_up_rounded;
      case MarketPhase.sideways:
        return Icons.trending_flat_rounded;
      case MarketPhase.bear:
        return Icons.trending_down_rounded;
      case MarketPhase.crisis:
        return Icons.thunderstorm_rounded;
    }
  }
}

class _BoardTileCell extends StatelessWidget {
  const _BoardTileCell({
    required this.tile,
    required this.isPlayerHere,
    required this.isCrisis,
    required this.isCompact,
    required this.onTap,
  });

  final BoardTile tile;
  final bool isPlayerHere;
  final bool isCrisis;
  final bool isCompact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = Color(tile.accentColorHex);
    final showDiscount =
        isCrisis && tile.type == BoardTileType.realEstateBusiness;

    return Tooltip(
      message: '${tile.title}: ${tile.description}',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(11),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 260),
            padding: EdgeInsets.all(isCompact ? 3 : 6),
            decoration: BoxDecoration(
              color: isPlayerHere
                  ? accent.withValues(alpha: 0.22)
                  : const Color(0xFF11192A),
              borderRadius: BorderRadius.circular(11),
              border: Border.all(
                color: isPlayerHere
                    ? accent
                    : accent.withValues(alpha: 0.45),
                width: isPlayerHere ? 2.2 : 1.1,
              ),
              boxShadow: isPlayerHere
                  ? [
                      BoxShadow(
                        color: accent.withValues(alpha: 0.42),
                        blurRadius: 10,
                      ),
                    ]
                  : null,
            ),
            child: Stack(
              children: [
                Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        _tileIcon(tile.type),
                        size: isCompact ? 16 : 22,
                        color: accent,
                      ),
                      SizedBox(height: isCompact ? 2 : 4),
                      Text(
                        isCompact ? tile.shortLabel : tile.title,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: isCompact ? 8.2 : 10.5,
                          fontWeight: FontWeight.w800,
                          height: 1.1,
                        ),
                      ),
                    ],
                  ),
                ),
                if (showDiscount)
                  Positioned(
                    top: 0,
                    right: 0,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 3,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.loss,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const Text(
                        '-20%',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 7.5,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  IconData _tileIcon(BoardTileType type) {
    switch (type) {
      case BoardTileType.startSalary:
        return Icons.flag_rounded;
      case BoardTileType.cryptoExchange:
        return Icons.currency_bitcoin_rounded;
      case BoardTileType.stocksEtf:
        return Icons.show_chart_rounded;
      case BoardTileType.realEstateBusiness:
        return Icons.apartment_rounded;
      case BoardTileType.futuresLeverage:
        return Icons.candlestick_chart_rounded;
      case BoardTileType.bankLoans:
        return Icons.account_balance_rounded;
      case BoardTileType.lifeEvent:
        return Icons.auto_awesome_rounded;
      case BoardTileType.marketNews:
        return Icons.newspaper_rounded;
      case BoardTileType.restEnergy:
        return Icons.battery_charging_full_rounded;
      case BoardTileType.taxesExpenses:
        return Icons.receipt_long_rounded;
    }
  }
}

class _PawnLegendDot extends StatelessWidget {
  const _PawnLegendDot({
    required this.color,
    required this.label,
    required this.isCompact,
  });

  final Color color;
  final String label;
  final bool isCompact;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: isCompact ? 7 : 9,
          height: isCompact ? 7 : 9,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 3),
        Text(
          label,
          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: isCompact ? 8.5 : 10,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
