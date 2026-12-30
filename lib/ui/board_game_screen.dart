import 'dart:async';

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
import 'widgets/quarter_summary_dialog.dart';
import 'widgets/rivals_panel.dart';
import 'widgets/victory_overlay.dart';

/// Main Futuristic Board Game Screen featuring deliberate step-by-step pacing,
/// 700ms animated dice roll, sequential AI turns, 1x/2x speed toggle,
/// QuarterSummaryDialog, floating feedback badges, and 3-tab bottom navigation.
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

  // Turn pacing & animation state
  bool _isTurnInProgress = false;
  bool _isRollingDice = false;
  bool _suppressAutoLifeDialog = false;
  int _speedMultiplier = 1; // 1x or 2x

  int? _visualPlayerPos;
  List<int>? _visualAiPositions;
  int? _visualDiceValue;
  double _diceSpinTurns = 0.0;
  int? _highlightedTileIndex;
  bool _startFlashActive = false;

  String _statusMessage = 'Tavo ėjimas! Paspausk „RIDENTI KAULIUKĄ“.';
  String? _rollButtonLabel;
  String? _floatingFeedbackText;
  Color? _floatingFeedbackColor;
  Timer? _feedbackTimer;

  String? _shownPendingEventKey;

  Duration _scaledMs(int baseMs) =>
      Duration(milliseconds: (baseMs / _speedMultiplier).round());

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
    _feedbackTimer?.cancel();
    widget.controller.removeListener(_handleControllerUpdate);
    super.dispose();
  }

  void _handleControllerUpdate() {
    if (_suppressAutoLifeDialog) return;
    final pending = widget.controller.player.pendingLifeEvent;
    if (pending == null) {
      _shownPendingEventKey = null;
      return;
    }

    final eventKey = '${widget.controller.player.currentQuarter}_${pending.id}';
    if (_shownPendingEventKey == eventKey) return;
    _shownPendingEventKey = eventKey;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _suppressAutoLifeDialog) return;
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

  void _toggleSpeed() {
    setState(() {
      _speedMultiplier = _speedMultiplier == 1 ? 2 : 1;
    });
  }

  void _showFloatingFeedback(String text, Color color) {
    _feedbackTimer?.cancel();
    setState(() {
      _floatingFeedbackText = text;
      _floatingFeedbackColor = color;
    });
    _feedbackTimer = Timer(_scaledMs(1800), () {
      if (!mounted) return;
      setState(() {
        _floatingFeedbackText = null;
        _floatingFeedbackColor = null;
      });
    });
  }

  Future<void> _handleRollDice() async {
    final controller = widget.controller;
    if (_isTurnInProgress ||
        controller.player.isGameOver ||
        controller.player.hasPendingLifeEvent) {
      return;
    }

    final tileCount = controller.boardTiles.length;
    final startPos = controller.player.boardPosition;
    final targetDice = controller.generateDiceValue();

    setState(() {
      _isTurnInProgress = true;
      _isRollingDice = true;
      _suppressAutoLifeDialog = true;
      _highlightedTileIndex = null;
      _startFlashActive = false;
      _visualPlayerPos = startPos;
      _visualAiPositions = controller.player.aiOpponents
          .map((ai) => ai.boardPosition)
          .toList();
      _rollButtonLabel = 'Ridenama...';
      _statusMessage = 'Kauliukas rieda...';
    });

    try {
      // 1. Dice tumbling animation (~700 ms at 1x, ~350 ms at 2x)
      const tumbleSteps = 7;
      for (var step = 0; step < tumbleSteps; step++) {
        if (!mounted) return;
        setState(() {
          _visualDiceValue = ((step * 2 + targetDice) % 6) + 1;
          _diceSpinTurns += 0.25;
        });
        await Future<void>.delayed(_scaledMs(100));
      }
      if (!mounted) return;

      setState(() {
        _isRollingDice = false;
        _visualDiceValue = targetDice;
        _statusMessage = 'Išridenta $targetDice! Judama lenta...';
        _rollButtonLabel = 'Eini ($targetDice)...';
      });

      // 2. Step-by-step player movement (~250 ms per tile at 1x, ~125 ms at 2x)
      var currentPos = startPos;
      for (var hop = 1; hop <= targetDice; hop++) {
        currentPos = (currentPos + 1) % tileCount;
        if (!mounted) return;
        final isStart = currentPos == 0;
        setState(() {
          _visualPlayerPos = currentPos;
          _startFlashActive = isStart;
        });
        await Future<void>.delayed(_scaledMs(250));
        if (isStart && mounted) {
          // Brief green highlight pause when passing/landing on tile 0 (STARTAS / ALGA)
          await Future<void>.delayed(_scaledMs(280));
          if (!mounted) return;
          setState(() => _startFlashActive = false);
        }
      }

      if (!mounted) return;

      // 3. Apply player roll logic in GameController (deferring AI rivals until after player modal)
      final result = controller.rollDice(
        forcedDiceValue: targetDice,
        advanceAiImmediately: false,
      );
      if (result == null || !mounted) return;

      setState(() {
        _visualPlayerPos = result.newPosition;
        _highlightedTileIndex = result.newPosition;
        _statusMessage = result.messageLt;
      });

      // Floating visual feedback badge for instant energy/cash changes
      if (result.energyDeltaApplied > 0) {
        _showFloatingFeedback(
          '+${result.energyDeltaApplied}% ⚡',
          AppColors.profit,
        );
      } else if (result.cashDeltaApplied < 0) {
        _showFloatingFeedback(
          Formatters.eur(result.cashDeltaApplied, decimals: 0),
          AppColors.loss,
        );
      } else if (result.passedStart) {
        _showFloatingFeedback('STARTAS • +ALGA', AppColors.profit);
      }

      // 4. QuarterSummaryDialog when crossing or landing on 0 (STARTAS / ALGA)
      if (result.passedStart &&
          !controller.player.isGameOver &&
          controller.player.lastQuarterSummary != null) {
        await showQuarterSummaryDialog(
          context: context,
          summary: controller.player.lastQuarterSummary!,
          currentExpenses: controller.player.essentialExpenses,
        );
      }
      if (!mounted || controller.player.isGameOver) return;

      // 5. Life Event modal (if triggered by quarter start or landing on Life Event tile)
      if (controller.player.pendingLifeEvent != null) {
        final pending = controller.player.pendingLifeEvent!;
        _shownPendingEventKey =
            '${controller.player.currentQuarter}_${pending.id}';
        await showLifeEventDialog(
          context: context,
          controller: controller,
          event: pending,
        );
      }
      if (!mounted || controller.player.isGameOver) return;

      // 6. Interactive tile modal (Crypto, ETF, NT, Futures, Bank, Market News)
      const interactiveTypes = <BoardTileType>{
        BoardTileType.cryptoExchange,
        BoardTileType.stocksEtf,
        BoardTileType.realEstateBusiness,
        BoardTileType.futuresLeverage,
        BoardTileType.bankLoans,
        BoardTileType.marketNews,
      };
      if (interactiveTypes.contains(result.landedTile.type)) {
        await showBoardTileModal(
          context: context,
          controller: controller,
          tile: result.landedTile,
          onOpenExchangeTab: () => setState(() => _selectedTabIndex = 1),
        );
      }
      if (!mounted || controller.player.isGameOver) return;

      // 7. Sequential AI opponent turns (Saulius -> Algirdas)
      await _runSequentialAiTurns();
    } finally {
      if (mounted) {
        setState(() {
          _isTurnInProgress = false;
          _isRollingDice = false;
          _suppressAutoLifeDialog = false;
          _visualPlayerPos = null;
          _visualAiPositions = null;
          _visualDiceValue = null;
          _startFlashActive = false;
          _rollButtonLabel = null;
          if (!widget.controller.player.isGameOver) {
            _statusMessage = 'Tavo ėjimas! Paspausk „RIDENTI KAULIUKĄ“.';
          }
        });
      }
    }
  }

  Future<void> _runSequentialAiTurns() async {
    final controller = widget.controller;
    final tileCount = controller.boardTiles.length;
    final aiCount = controller.player.aiOpponents.length;
    if (aiCount == 0) return;

    final currentPositions = controller.player.aiOpponents
        .map((ai) => ai.boardPosition)
        .toList();

    for (var i = 0; i < aiCount; i++) {
      if (!mounted || controller.player.isGameOver) return;
      final rivalName = controller.player.aiOpponents[i].name;
      final turnLabel = i == 0
          ? 'Sauliaus ėjimas...'
          : (i == 1 ? 'Algirdo ėjimas...' : '$rivalName ėjimas...');

      setState(() {
        _highlightedTileIndex = null;
        _statusMessage = turnLabel;
        _rollButtonLabel = turnLabel;
        _visualAiPositions = List<int>.from(currentPositions);
      });

      final aiResult = controller.advanceSingleAiOpponent(i);
      if (aiResult == null) continue;

      // Animate this AI rival stepping across ~500 ms total (~250 ms at 2x)
      final steps = aiResult.diceValue;
      final perStepMs = (500 / steps).round().clamp(65, 200);
      var pos = aiResult.previousPosition;
      for (var hop = 0; hop < steps; hop++) {
        pos = (pos + 1) % tileCount;
        currentPositions[i] = pos;
        if (!mounted) return;
        setState(() {
          _visualAiPositions = List<int>.from(currentPositions);
        });
        await Future<void>.delayed(_scaledMs(perStepMs));
      }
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
                      speedMultiplier: _speedMultiplier,
                      onToggleSpeed: _toggleSpeed,
                      onRequestNewGame: _confirmNewGame,
                    ),
                    Expanded(
                      child: IndexedStack(
                        index: _selectedTabIndex,
                        children: [
                          // Tab 0: 5x5 Futuristic Neon Board
                          _BoardTabView(
                            controller: controller,
                            isRollingDice: _isRollingDice,
                            isRollLocked: _isTurnInProgress,
                            statusMessage: _statusMessage,
                            rollButtonLabel: _rollButtonLabel,
                            displayPlayerPosition: _visualPlayerPos,
                            displayAiPositions: _visualAiPositions,
                            displayDiceValue: _visualDiceValue,
                            diceSpinTurns: _diceSpinTurns,
                            highlightedTileIndex: _highlightedTileIndex,
                            startFlashActive: _startFlashActive,
                            pawnStepDuration: _scaledMs(210),
                            floatingFeedbackText: _floatingFeedbackText,
                            floatingFeedbackColor: _floatingFeedbackColor,
                            onRollDice: _handleRollDice,
                            onTileTap: (tile) {
                              if (_isTurnInProgress) return;
                              showBoardTileModal(
                                context: context,
                                controller: controller,
                                tile: tile,
                                onOpenExchangeTab: () =>
                                    setState(() => _selectedTabIndex = 1),
                              );
                            },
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
    required this.isRollLocked,
    required this.statusMessage,
    required this.rollButtonLabel,
    required this.displayPlayerPosition,
    required this.displayAiPositions,
    required this.displayDiceValue,
    required this.diceSpinTurns,
    required this.highlightedTileIndex,
    required this.startFlashActive,
    required this.pawnStepDuration,
    required this.floatingFeedbackText,
    required this.floatingFeedbackColor,
    required this.onRollDice,
    required this.onTileTap,
  });

  final GameController controller;
  final bool isRollingDice;
  final bool isRollLocked;
  final String statusMessage;
  final String? rollButtonLabel;
  final int? displayPlayerPosition;
  final List<int>? displayAiPositions;
  final int? displayDiceValue;
  final double diceSpinTurns;
  final int? highlightedTileIndex;
  final bool startFlashActive;
  final Duration pawnStepDuration;
  final String? floatingFeedbackText;
  final Color? floatingFeedbackColor;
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
              isRollLocked: isRollLocked,
              statusMessage: statusMessage,
              rollButtonLabel: rollButtonLabel,
              displayPlayerPosition: displayPlayerPosition,
              displayAiPositions: displayAiPositions,
              displayDiceValue: displayDiceValue,
              diceSpinTurns: diceSpinTurns,
              highlightedTileIndex: highlightedTileIndex,
              startFlashActive: startFlashActive,
              pawnStepDuration: pawnStepDuration,
              floatingFeedbackText: floatingFeedbackText,
              floatingFeedbackColor: floatingFeedbackColor,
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
    required this.speedMultiplier,
    required this.onToggleSpeed,
    required this.onRequestNewGame,
  });

  final GameController controller;
  final int speedMultiplier;
  final VoidCallback onToggleSpeed;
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
              const SizedBox(width: 6),
              // 1x / 2x Animation Speed Toggle
              Tooltip(
                message: 'Animacijų greitis: ${speedMultiplier}x',
                child: OutlinedButton(
                  onPressed: onToggleSpeed,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(44, 34),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    foregroundColor: speedMultiplier == 2
                        ? AppColors.accent
                        : AppColors.textSecondary,
                    side: BorderSide(
                      color: speedMultiplier == 2
                          ? AppColors.accent
                          : AppColors.border,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(9),
                    ),
                  ),
                  child: Text(
                    '${speedMultiplier}x',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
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
