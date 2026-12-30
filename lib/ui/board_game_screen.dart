import 'package:material_ui/material_ui.dart';

import '../engine/game_controller.dart';
import '../models/board_tile.dart';
import 'app_theme.dart';
import 'dashboard_screen.dart';
import 'formatters.dart';
import 'widgets/board_grid.dart';
import 'widgets/board_tile_modal.dart';
import 'widgets/life_event_dialog.dart';
import 'widgets/macro_news_banner.dart';
import 'widgets/rivals_panel.dart';
import 'widgets/victory_overlay.dart';

/// Main Stage 5 Futuristic Board Game Screen featuring a 5x5 (16-tile) neon board,
/// procedural dice, 2 AI competitors, and 3-tab bottom navigation.
class BoardGameScreen extends StatefulWidget {
  const BoardGameScreen({
    super.key,
    required this.controller,
    required this.onStartNewGameSetup,
  });

  final GameController controller;
  final VoidCallback onStartNewGameSetup;

  @override
  State<BoardGameScreen> createState() => _BoardGameScreenState();
}

class _BoardGameScreenState extends State<BoardGameScreen> {
  int _selectedTabIndex = 0;
  bool _isRolling = false;
  String _statusMessage = 'Paspauskite „RIDENTI KAULIUKĄ“, kad pradėtumėte ėjimą!';
  String? _shownPendingEventKey;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_handleControllerUpdate);
    _handleControllerUpdate();
  }

  @override
  void didUpdateWidget(covariant BoardGameScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_handleControllerUpdate);
      widget.controller.addListener(_handleControllerUpdate);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_handleControllerUpdate);
    super.dispose();
  }

  void _handleControllerUpdate() {
    final pending = widget.controller.player.pendingLifeEvent;
    if (pending == null) {
      _shownPendingEventKey = null;
      return;
    }

    final eventKey = '${widget.controller.player.currentQuarter}_${pending.id}';
    if (_shownPendingEventKey == eventKey) return;
    _shownPendingEventKey = eventKey;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final currentPending = widget.controller.player.pendingLifeEvent;
      if (currentPending != null) {
        showLifeEventDialog(
          context: context,
          controller: widget.controller,
          event: currentPending,
        );
      }
    });
  }

  Future<void> _handleRollDice() async {
    if (_isRolling ||
        widget.controller.player.isGameOver ||
        widget.controller.player.hasPendingLifeEvent) {
      return;
    }

    setState(() => _isRolling = true);
    await Future<void>.delayed(const Duration(milliseconds: 220));
    if (!mounted) return;

    final result = widget.controller.rollDice();
    setState(() {
      _isRolling = false;
      if (result != null) {
        _statusMessage = result.messageLt;
      }
    });

    if (result == null || !mounted || widget.controller.player.isGameOver) {
      return;
    }

    // Open interactive modal for actionable tiles (except life events which open AlertDialog).
    final interactiveTypes = <BoardTileType>{
      BoardTileType.cryptoExchange,
      BoardTileType.stocksEtf,
      BoardTileType.realEstateBusiness,
      BoardTileType.futuresLeverage,
      BoardTileType.bankLoans,
      BoardTileType.marketNews,
    };

    if (interactiveTypes.contains(result.landedTile.type) &&
        !widget.controller.player.hasPendingLifeEvent) {
      await Future<void>.delayed(const Duration(milliseconds: 260));
      if (!mounted || widget.controller.player.hasPendingLifeEvent) return;
      await showBoardTileModal(
        context: context,
        controller: widget.controller,
        tile: result.landedTile,
        onOpenExchangeTab: () => setState(() => _selectedTabIndex = 1),
      );
    } else if (!result.triggeredLifeEvent) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result.messageLt),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _confirmNewGame() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.surface,
          title: const Text('Naujas žaidimas'),
          content: const Text(
            'Ar tikrai norite pradėti iš naujo? Visas išsaugotas progresas bus ištrintas ir grįšite į profilio kūrimą.',
            style: TextStyle(color: AppColors.textSecondary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Atšaukti'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.loss),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Pradėti iš naujo'),
            ),
          ],
        );
      },
    );

    if (confirmed == true) {
      await widget.controller.resetGame();
      widget.onStartNewGameSetup();
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final player = controller.player;

        return Scaffold(
          body: SafeArea(
            child: Stack(
              children: [
                Column(
                  children: [
                    _BoardHudBar(
                      controller: controller,
                      onRequestNewGame: _confirmNewGame,
                    ),
                    Expanded(
                      child: IndexedStack(
                        index: _selectedTabIndex,
                        children: [
                          // Tab 0: 5x5 Futuristic Neon Board
                          _BoardTabView(
                            controller: controller,
                            isRollingDice: _isRolling,
                            statusMessage: _statusMessage,
                            onRollDice: _handleRollDice,
                            onTileTap: (tile) => showBoardTileModal(
                              context: context,
                              controller: controller,
                              tile: tile,
                              onOpenExchangeTab: () =>
                                  setState(() => _selectedTabIndex = 1),
                            ),
                          ),

                          // Tab 1: Full Stage 1–3 Portfolio, Exchange, Charts, Futures & Loans
                          DashboardScreen(
                            controller: controller,
                            embedded: true,
                            onConfirmedNewGame: () async {
                              await controller.resetGame();
                              widget.onStartNewGameSetup();
                            },
                          ),

                          // Tab 2: ActionsCard + AI Rivals Financial Freedom Race
                          RivalsPanel(controller: controller),
                        ],
                      ),
                    ),
                  ],
                ),

                if (player.isGameOver)
                  VictoryOverlay(
                    controller: controller,
                    onStartNewLife: () async {
                      await controller.resetGame();
                      widget.onStartNewGameSetup();
                    },
                  ),
              ],
            ),
          ),
          bottomNavigationBar: NavigationBar(
            backgroundColor: AppColors.surface,
            indicatorColor: Color(player.profile.avatarStyle.colorHex)
                .withValues(alpha: 0.22),
            selectedIndex: _selectedTabIndex,
            onDestinationSelected: (idx) =>
                setState(() => _selectedTabIndex = idx),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.casino_outlined),
                selectedIcon: Icon(Icons.casino_rounded),
                label: 'Lenta',
              ),
              NavigationDestination(
                icon: Icon(Icons.candlestick_chart_outlined),
                selectedIcon: Icon(Icons.candlestick_chart_rounded),
                label: 'Portfelis & Birža',
              ),
              NavigationDestination(
                icon: Icon(Icons.groups_outlined),
                selectedIcon: Icon(Icons.groups_rounded),
                label: 'Veiksmai & Varžovai',
              ),
            ],
          ),
        );
      },
    );
  }
}

class _BoardTabView extends StatelessWidget {
  const _BoardTabView({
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
    final player = controller.player;

    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      child: Column(
        children: [
          if (player.isBurnedOut && !player.isGameOver)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.loss.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.loss.withValues(alpha: 0.7)),
              ),
              child: const Text(
                '⚠ PERDEGIMAS: energija < 20% – šiame ketvirtyje tik 1 veiksmų taškas!',
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          if (player.currentMacroEvent != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: MacroNewsBanner(event: player.currentMacroEvent!),
            ),
          Expanded(
            child: BoardGrid(
              controller: controller,
              isRollingDice: isRollingDice,
              statusMessage: statusMessage,
              onRollDice: onRollDice,
              onTileTap: onTileTap,
            ),
          ),
        ],
      ),
    );
  }
}

class _BoardHudBar extends StatelessWidget {
  const _BoardHudBar({
    required this.controller,
    required this.onRequestNewGame,
  });

  final GameController controller;
  final VoidCallback onRequestNewGame;

  @override
  Widget build(BuildContext context) {
    final player = controller.player;
    final passiveIncome = controller.quarterlyPassiveIncome;
    final totalExpenses = controller.totalQuarterlyExpenses;
    final freedomPct = (controller.freedomRatio * 100.0).clamp(0.0, 999.0);
    final isBurnoutRisk = player.isBurnoutRisk;

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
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
                  spacing: 7,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _HudBadge(
                      icon: Icons.calendar_today_rounded,
                      text:
                          'Metai ${player.currentYear} / 10 • Q${player.quarterInYear} (${player.currentQuarter}/${player.maxQuarters})',
                      color: AppColors.textPrimary,
                    ),
                    _HudBadge(
                      icon: Icons.account_balance_wallet_rounded,
                      text: Formatters.eur(player.cash, decimals: 0),
                      color:
                          player.cash >= 0 ? AppColors.profit : AppColors.loss,
                    ),
                    _HudBadge(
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
                    _HudBadge(
                      icon: Icons.flash_on_rounded,
                      text:
                          'Veiksmai: ${player.actionPoints}/${player.maxActionPoints}',
                      color: player.isBurnedOut
                          ? AppColors.loss
                          : AppColors.textPrimary,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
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
          const SizedBox(height: 6),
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
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: controller.freedomProgress,
              minHeight: 7,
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

class _HudBadge extends StatelessWidget {
  const _HudBadge({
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
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: highlighted
            ? color.withValues(alpha: 0.16)
            : AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: highlighted ? color.withValues(alpha: 0.75) : AppColors.border,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              text,
              style: TextStyle(
                color: color,
                fontSize: 11.5,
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
