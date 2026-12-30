import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../engine/run_controller.dart';
import '../models/models.dart';
import 'app_theme.dart';
import 'formatters.dart';
import 'shop_screen.dart';
import 'widgets/end_game_overlay.dart';
import 'widgets/playing_card_widget.dart';
import 'widgets/risk_thermometer.dart';

/// Main futuristic OLED/Neon Casino-Terminal screen for Juodoji Gulbė (Black Swan).
class GameScreen extends StatefulWidget {
  const GameScreen({
    super.key,
    required this.controller,
  });

  final RunController controller;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  bool _flashScoreBurst = false;
  HandEvaluation? _burstEvaluation;
  Timer? _burstTimer;

  @override
  void dispose() {
    _burstTimer?.cancel();
    super.dispose();
  }

  void _onPlaySelected() {
    final eval = widget.controller.playSelectedCards();
    if (eval == null) return;

    _burstTimer?.cancel();
    setState(() {
      _flashScoreBurst = true;
      _burstEvaluation = eval;
    });
    _burstTimer = Timer(const Duration(milliseconds: 900), () {
      if (!mounted) return;
      setState(() {
        _flashScoreBurst = false;
        _burstEvaluation = null;
      });
    });
  }

  Future<void> _confirmNewGame() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.surface,
          title: const Text('Naujas žaidimas'),
          content: const Text(
            'Ar tikrai norite pradėti naują „Juodosios Gulbės“ žaidimą nuo 1 raundo?',
            style: TextStyle(color: AppColors.textSecondary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Atšaukti'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.crimson),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Pradėti iš naujo'),
            ),
          ],
        );
      },
    );

    if (confirmed == true) {
      _burstTimer?.cancel();
      setState(() {
        _flashScoreBurst = false;
        _burstEvaluation = null;
      });
      widget.controller.startNewRun();
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final state = controller.state;

        // Automatically render Black Market Shop between rounds.
        if (state.phase == RunPhase.shop) {
          return ShopScreen(controller: controller);
        }

        final preview = controller.previewEvaluation;
        final hasSelection = state.selectedCardUids.isNotEmpty;
        final shownEval =
            _flashScoreBurst && _burstEvaluation != null ? _burstEvaluation! : preview;
        final showPreviewRisk = hasSelection && !_flashScoreBurst;

        return Scaffold(
          body: Stack(
            children: [
              // Procedural OLED cyber terminal backdrop
              Positioned.fill(
                child: CustomPaint(
                  painter: _OledBackdropPainter(
                    isBoss: state.roundConfig.isBoss,
                    highRisk: state.risk >= 75,
                  ),
                ),
              ),

              SafeArea(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final isCompact = constraints.maxWidth < 640;

                    return Column(
                      children: [
                        // TOP HUD BAR
                        _TopHudPanel(
                          state: state,
                          previewRisk:
                              showPreviewRisk ? preview.resultingRisk : null,
                          marginCallPreview: showPreviewRisk &&
                              preview.marginCallTriggered,
                          onNewGame: _confirmNewGame,
                        ),

                        // CENTER SCORING ZONE
                        Expanded(
                          child: Center(
                            child: SingleChildScrollView(
                              padding: EdgeInsets.symmetric(
                                horizontal: isCompact ? 10 : 20,
                                vertical: 8,
                              ),
                              child: ConstrainedBox(
                                constraints:
                                    const BoxConstraints(maxWidth: 780),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (state.roundConfig.isBoss)
                                      _BossWarningStrip(
                                        round: state.roundConfig,
                                      ),
                                    if (state.lastEventBanner != null) ...[
                                      const SizedBox(height: 8),
                                      _EventBanner(
                                        text: state.lastEventBanner!,
                                        isDanger: state.lastEventBanner!
                                                .contains('MARGIN CALL') ||
                                            state.lastEventBanner!
                                                .contains('SEC AUDITAS'),
                                      ),
                                    ],
                                    const SizedBox(height: 12),
                                    _CenterScoringDisplay(
                                      evaluation: shownEval,
                                      isBursting: _flashScoreBurst,
                                      hasSelection: hasSelection,
                                      isCompact: isCompact,
                                    ),
                                    const SizedBox(height: 10),
                                    Wrap(
                                      spacing: 12,
                                      runSpacing: 6,
                                      alignment: WrapAlignment.center,
                                      children: [
                                        _MiniStatBadge(
                                          icon: Icons.style_rounded,
                                          label:
                                              'Kaladėje: ${state.drawPile.length} / ${state.deck.length}',
                                          color: AppColors.textSecondary,
                                        ),
                                        _MiniStatBadge(
                                          icon: Icons.play_circle_outline_rounded,
                                          label:
                                              'Ėjimai: ${state.handsRemaining} / ${state.maxHands}',
                                          color: AppColors.cyan,
                                        ),
                                        _MiniStatBadge(
                                          icon: Icons.swap_horiz_rounded,
                                          label:
                                              'Pakeitimai: ${state.discardsRemaining} / ${state.maxDiscards}',
                                          color: AppColors.gold,
                                        ),
                                        _MiniStatBadge(
                                          icon: Icons.toll_rounded,
                                          label: 'Žetonai: ${state.tokens}',
                                          color: AppColors.gold,
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),

                        // BOTTOM HAND + ACTION CONTROLS
                        Container(
                          padding: EdgeInsets.fromLTRB(
                            isCompact ? 8 : 16,
                            14,
                            isCompact ? 8 : 16,
                            12,
                          ),
                          decoration: const BoxDecoration(
                            color: Color(0xE6090E1B),
                            border: Border(
                              top: BorderSide(color: AppColors.border),
                            ),
                          ),
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 900),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  SizedBox(
                                    height: isCompact ? 148 : 186,
                                    child: Row(
                                      children: [
                                        for (var i = 0;
                                            i < state.hand.length;
                                            i++) ...[
                                          Expanded(
                                            child: PlayingCardWidget(
                                              card: state.hand[i],
                                              isSelected: state.selectedCardUids
                                                  .contains(state.hand[i].uid),
                                              selectionOrder:
                                                  _selectionOrderFor(
                                                state,
                                                state.hand[i].uid,
                                              ),
                                              isCompact: isCompact,
                                              onTap: () =>
                                                  controller.toggleCardSelection(
                                                state.hand[i].uid,
                                              ),
                                            ),
                                          ),
                                          if (i < state.hand.length - 1)
                                            SizedBox(width: isCompact ? 5 : 10),
                                        ],
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Row(
                                    children: [
                                      Expanded(
                                        flex: 3,
                                        child: SizedBox(
                                          height: 48,
                                          child: FilledButton.icon(
                                            onPressed: controller.canPlaySelected
                                                ? _onPlaySelected
                                                : null,
                                            style: FilledButton.styleFrom(
                                              backgroundColor:
                                                  showPreviewRisk &&
                                                          preview
                                                              .marginCallTriggered
                                                      ? AppColors.crimson
                                                      : AppColors.emerald,
                                              foregroundColor:
                                                  showPreviewRisk &&
                                                          preview
                                                              .marginCallTriggered
                                                      ? Colors.white
                                                      : const Color(0xFF04140B),
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(12),
                                              ),
                                            ),
                                            icon: const Icon(
                                                Icons.bolt_rounded),
                                            label: FittedBox(
                                              fit: BoxFit.scaleDown,
                                              child: Text(
                                                'SUŽAISTI (${state.selectedCardUids.length}/3)',
                                                style: const TextStyle(
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w900,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        flex: 2,
                                        child: SizedBox(
                                          height: 48,
                                          child: OutlinedButton.icon(
                                            onPressed:
                                                controller.canDiscardSelected
                                                    ? controller
                                                        .discardSelectedCards
                                                    : null,
                                            style: OutlinedButton.styleFrom(
                                              foregroundColor: AppColors.gold,
                                              side: BorderSide(
                                                color: controller
                                                        .canDiscardSelected
                                                    ? AppColors.gold
                                                    : AppColors.border,
                                              ),
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(12),
                                              ),
                                            ),
                                            icon: const Icon(
                                                Icons.swap_horiz_rounded),
                                            label: FittedBox(
                                              fit: BoxFit.scaleDown,
                                              child: Text(
                                                'PAKEISTI KORTAS (${state.discardsRemaining})',
                                                style: const TextStyle(
                                                  fontSize: 12.5,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),

              if (state.phase == RunPhase.won || state.phase == RunPhase.lost)
                EndGameOverlay(
                  state: state,
                  onRestart: controller.startNewRun,
                ),
            ],
          ),
        );
      },
    );
  }

  int? _selectionOrderFor(RunState state, String uid) {
    if (!state.selectedCardUids.contains(uid)) return null;
    // Left-to-right hand evaluation order (1..3)
    var order = 0;
    for (final card in state.hand) {
      if (state.selectedCardUids.contains(card.uid)) {
        order += 1;
        if (card.uid == uid) return order;
      }
    }
    return null;
  }
}

class _TopHudPanel extends StatelessWidget {
  const _TopHudPanel({
    required this.state,
    required this.previewRisk,
    required this.marginCallPreview,
    required this.onNewGame,
  });

  final RunState state;
  final int? previewRisk;
  final bool marginCallPreview;
  final VoidCallback onNewGame;

  @override
  Widget build(BuildContext context) {
    final parachuteReady = state.hasRelic(RelicType.goldenParachute) &&
        !state.goldenParachuteUsedThisRound;

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Flexible(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: (state.roundConfig.isBoss
                            ? AppColors.crimson
                            : AppColors.cyan)
                        .withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: state.roundConfig.isBoss
                          ? AppColors.crimson
                          : AppColors.cyan,
                    ),
                  ),
                  child: Text(
                    'JUODOJI GULBĖ  •  Raundas ${state.roundNumber} / ${state.totalRounds}',
                    style: TextStyle(
                      color: state.roundConfig.isBoss
                          ? AppColors.crimson
                          : AppColors.cyan,
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: 'Naujas žaidimas',
                onPressed: onNewGame,
                icon: const Icon(
                  Icons.refresh_rounded,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),

          // Profit Target Progress Bar + Risk Thermometer
          LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 680;
              final profitWidget = _ProfitProgressBox(state: state);
              final riskWidget = RiskThermometer(
                risk: state.risk,
                previewRisk: previewRisk,
                marginCallPreview: marginCallPreview,
                parachuteReady: parachuteReady,
              );

              if (wide) {
                return Row(
                  children: [
                    Expanded(flex: 3, child: profitWidget),
                    const SizedBox(width: 10),
                    Expanded(flex: 2, child: riskWidget),
                  ],
                );
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  profitWidget,
                  const SizedBox(height: 6),
                  riskWidget,
                ],
              );
            },
          ),

          // Active Relics strip
          if (state.relics.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final relic in state.relics)
                  _RelicChip(
                    relic: relic,
                    isSpent: relic.type == RelicType.goldenParachute &&
                        state.goldenParachuteUsedThisRound,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _ProfitProgressBox extends StatelessWidget {
  const _ProfitProgressBox({required this.state});

  final RunState state;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'PELNO TIKSLAS',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              Text(
                '${Formatters.eur(state.roundProfit)} / ${Formatters.eur(state.targetProfit)}',
                style: const TextStyle(
                  color: AppColors.emerald,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: LinearProgressIndicator(
              value: state.roundProgress,
              minHeight: 10,
              backgroundColor: const Color(0xFF070B15),
              valueColor:
                  const AlwaysStoppedAnimation<Color>(AppColors.emerald),
            ),
          ),
        ],
      ),
    );
  }
}

class _RelicChip extends StatelessWidget {
  const _RelicChip({
    required this.relic,
    required this.isSpent,
  });

  final Relic relic;
  final bool isSpent;

  @override
  Widget build(BuildContext context) {
    final accent = isSpent ? AppColors.textSecondary : Color(relic.accentColorHex);

    return Tooltip(
      message: '${relic.name}: ${relic.description}',
      child: InkWell(
        onTap: () {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('${relic.name} — ${relic.description}'),
              duration: const Duration(seconds: 3),
            ),
          );
        },
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: accent.withValues(alpha: 0.65)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.auto_awesome_rounded, size: 13, color: accent),
              const SizedBox(width: 4),
              Text(
                isSpent ? '${relic.name} (panaud.)' : relic.name,
                style: TextStyle(
                  color: accent,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BossWarningStrip extends StatelessWidget {
  const _BossWarningStrip({required this.round});

  final RoundConfig round;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.crimson.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.crimson, width: 1.4),
      ),
      child: Row(
        children: [
          const Icon(Icons.warning_amber_rounded,
              color: AppColors.crimson, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  round.bossTitle ?? 'BOSAS',
                  style: const TextStyle(
                    color: AppColors.crimson,
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  round.bossDescription ?? '',
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EventBanner extends StatelessWidget {
  const _EventBanner({
    required this.text,
    required this.isDanger,
  });

  final String text;
  final bool isDanger;

  @override
  Widget build(BuildContext context) {
    final color = isDanger ? AppColors.crimson : AppColors.gold;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.7)),
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _CenterScoringDisplay extends StatelessWidget {
  const _CenterScoringDisplay({
    required this.evaluation,
    required this.isBursting,
    required this.hasSelection,
    required this.isCompact,
  });

  final HandEvaluation evaluation;
  final bool isBursting;
  final bool hasSelection;
  final bool isCompact;

  @override
  Widget build(BuildContext context) {
    final isMarginCall = evaluation.marginCallTriggered;
    final borderColor = isMarginCall
        ? AppColors.crimson
        : (isBursting
            ? AppColors.emerald
            : (hasSelection ? AppColors.cyan : AppColors.border));

    return AnimatedScale(
      scale: isBursting ? 1.04 : 1.0,
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOutBack,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: EdgeInsets.symmetric(
          horizontal: isCompact ? 12 : 22,
          vertical: isCompact ? 14 : 20,
        ),
        decoration: BoxDecoration(
          color: isMarginCall
              ? AppColors.crimson.withValues(alpha: 0.16)
              : AppColors.surface.withValues(alpha: 0.94),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: borderColor,
            width: isBursting || isMarginCall ? 2.4 : 1.4,
          ),
          boxShadow: [
            BoxShadow(
              color: borderColor.withValues(alpha: isBursting ? 0.45 : 0.16),
              blurRadius: isBursting ? 26 : 16,
            ),
          ],
        ),
        child: Column(
          children: [
            Text(
              isBursting
                  ? (isMarginCall
                      ? 'MARGIN CALL! ĖJIMO PELNAS ANULIUOTAS'
                      : 'SUŽAISTA KOMBINACIJA!')
                  : (hasSelection
                      ? 'KOMBINACIJOS PROGNOZĖ (IŠ KAIRĖS Į DEŠINĘ)'
                      : 'PASIRINK IKI 3 KORTŲ RANKOJE'),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: isMarginCall
                    ? AppColors.crimson
                    : (isBursting
                        ? AppColors.emerald
                        : AppColors.textSecondary),
                fontSize: isCompact ? 10 : 11.5,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.7,
              ),
            ),
            const SizedBox(height: 12),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _ScorePill(
                    label: 'BASE €',
                    value: Formatters.eur(evaluation.baseProfit),
                    color: AppColors.cyan,
                    isCompact: isCompact,
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Text(
                      '×',
                      style: TextStyle(
                        color: AppColors.gold,
                        fontSize: isCompact ? 22 : 30,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  _ScorePill(
                    label: 'MULT x',
                    value: Formatters.mult(evaluation.multiplier),
                    color: AppColors.gold,
                    isCompact: isCompact,
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Text(
                      '=',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: isCompact ? 22 : 30,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  _ScorePill(
                    label: 'PELNAS €',
                    value: Formatters.eur(evaluation.finalProfit),
                    color:
                        isMarginCall ? AppColors.crimson : AppColors.emerald,
                    isCompact: isCompact,
                    emphasized: true,
                  ),
                ],
              ),
            ),
            if (hasSelection && !isBursting) ...[
              if (evaluation.marginCallTriggered) ...[
                const SizedBox(height: 8),
                const Text(
                  '⚠ PAVOJUS: Ši kombinacija sukels MARGIN CALL (0 € pelno)!',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.crimson,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ] else if (evaluation.parachuteSaved) ...[
                const SizedBox(height: 8),
                const Text(
                  'Auksinis parašiutas apsaugos nuo Margin Call (rizika sustos ties 95%).',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.gold,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ] else if (evaluation.secAuditPenaltyApplied) ...[
                const SizedBox(height: 8),
                const Text(
                  '⚠ SEC Auditas: sužaidus >1 rizikingą kortą, Mult sumažės perpus!',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.crimson,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class _ScorePill extends StatelessWidget {
  const _ScorePill({
    required this.label,
    required this.value,
    required this.color,
    required this.isCompact,
    this.emphasized = false,
  });

  final String label;
  final String value;
  final Color color;
  final bool isCompact;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isCompact ? 10 : 16,
        vertical: isCompact ? 7 : 10,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: emphasized ? 0.18 : 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: color.withValues(alpha: emphasized ? 0.9 : 0.55),
          width: emphasized ? 1.8 : 1.1,
        ),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: TextStyle(
              color: color.withValues(alpha: 0.85),
              fontSize: 9.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: isCompact ? 18 : 26,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniStatBadge extends StatelessWidget {
  const _MiniStatBadge({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _OledBackdropPainter extends CustomPainter {
  const _OledBackdropPainter({
    required this.isBoss,
    required this.highRisk,
  });

  final bool isBoss;
  final bool highRisk;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..color = AppColors.background);

    final glowColor = (isBoss || highRisk) ? AppColors.crimson : AppColors.cyan;

    // Subtle radial OLED spotlight
    canvas.drawCircle(
      Offset(size.width * 0.5, size.height * 0.42),
      size.width * 0.55,
      Paint()
        ..shader = RadialGradient(
          colors: [
            glowColor.withValues(alpha: 0.11),
            Colors.transparent,
          ],
        ).createShader(
          Rect.fromCircle(
            center: Offset(size.width * 0.5, size.height * 0.42),
            radius: size.width * 0.55,
          ),
        ),
    );

    // Subtle cyber grid lines
    final gridPaint = Paint()
      ..color = glowColor.withValues(alpha: 0.045)
      ..strokeWidth = 1.0;
    for (double x = 0; x < size.width; x += 52) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (double y = 0; y < size.height; y += 52) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _OledBackdropPainter oldDelegate) =>
      oldDelegate.isBoss != isBoss || oldDelegate.highRisk != highRisk;
}
