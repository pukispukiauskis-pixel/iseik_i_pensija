import 'package:material_ui/material_ui.dart';

import '../../engine/game_controller.dart';
import '../../models/player_state.dart';
import 'app_theme.dart';
import 'formatters.dart';
import 'widgets/actions_card.dart';
import 'widgets/asset_card.dart';
import 'widgets/asset_chart_dialog.dart';
import 'widgets/bank_loans_card.dart';
import 'widgets/futures_position_card.dart';
import 'widgets/hud_header.dart';
import 'widgets/life_event_dialog.dart';
import 'widgets/macro_news_banner.dart';
import 'widgets/trade_dialogs.dart';

/// Main Dashboard screen optimized for both Windows desktop and Android mobile layouts.
/// Integrates Macro news, Life Event modals, Player Actions, Burnout alerts, Bank/Loans,
/// and fl_chart price history dialogs.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({
    super.key,
    required this.controller,
    this.onConfirmedNewGame,
    this.embedded = false,
  });

  final GameController controller;

  /// Optional override invoked after confirming New Game (e.g., to return to SetupScreen).
  final Future<void> Function()? onConfirmedNewGame;

  /// When true, renders as an embedded tab inside BoardGameScreen without duplicating AppBar/modals.
  final bool embedded;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  String? _shownPendingEventKey;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_handleControllerUpdate);
    // In case a saved game loaded with an unresolved Life Event card.
    _handleControllerUpdate();
  }

  @override
  void didUpdateWidget(covariant DashboardScreen oldWidget) {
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
    if (widget.embedded) return;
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

  Future<void> _confirmNewGame() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.surface,
          title: const Text('Naujas žaidimas'),
          content: const Text(
            'Ar tikrai norite pradėti iš naujo? Visas išsaugotas progresas bus ištrintas.',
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
      if (widget.onConfirmedNewGame != null) {
        await widget.onConfirmedNewGame!();
      } else {
        await widget.controller.resetGame();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final player = controller.player;
        final canTrade = !player.isGameOver &&
            !player.hasPendingLifeEvent &&
            player.actionPoints > 0;

        final bodyContent = SafeArea(
          top: !widget.embedded,
          bottom: !widget.embedded,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= 960;

              return Column(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (!widget.embedded) ...[
                            HudHeader(controller: controller),
                            if (player.isBurnedOut && !player.isGameOver) ...[
                              const SizedBox(height: 12),
                              const _BurnoutWarningBanner(),
                            ],
                          ],
                          if (player.currentMacroEvent != null) ...[
                            if (!widget.embedded) const SizedBox(height: 12),
                            MacroNewsBanner(event: player.currentMacroEvent!),
                          ],
                          if (player.pendingLifeEvent != null &&
                              !widget.embedded) ...[
                            const SizedBox(height: 12),
                            _PendingLifeEventBanner(
                              title: player.pendingLifeEvent!.title,
                              onOpen: () => showLifeEventDialog(
                                context: context,
                                controller: controller,
                                event: player.pendingLifeEvent!,
                              ),
                            ),
                          ],
                          if (player.isGameOver && !widget.embedded) ...[
                            const SizedBox(height: 12),
                            _GameOverBanner(
                              player: player,
                              onRestart: () => controller.resetGame(),
                            ),
                          ],
                          if (player.lastQuarterSummary != null) ...[
                            const SizedBox(height: 12),
                            _QuarterSummaryBanner(
                              summary: player.lastQuarterSummary!,
                            ),
                          ],
                          const SizedBox(height: 16),
                          if (isWide)
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  flex: 6,
                                  child: _AssetsSection(
                                    controller: controller,
                                    canTrade: canTrade,
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  flex: 4,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      ActionsCard(controller: controller),
                                      const SizedBox(height: 16),
                                      BankLoansCard(controller: controller),
                                      const SizedBox(height: 16),
                                      _FuturesSection(
                                        controller: controller,
                                        canTrade: canTrade,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            )
                          else ...[
                            ActionsCard(controller: controller),
                            const SizedBox(height: 16),
                            _AssetsSection(
                              controller: controller,
                              canTrade: canTrade,
                            ),
                            const SizedBox(height: 16),
                            BankLoansCard(controller: controller),
                            const SizedBox(height: 18),
                            _FuturesSection(
                              controller: controller,
                              canTrade: canTrade,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  if (!widget.embedded)
                    _BottomActionBar(controller: controller),
                ],
              );
            },
          ),
        );

        if (widget.embedded) {
          return bodyContent;
        }

        return Scaffold(
          appBar: AppBar(
            title: const Text(
              'Išeik į pensiją per 10 metų',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
            ),
            actions: [
              IconButton(
                tooltip: 'Naujas žaidimas',
                onPressed: _confirmNewGame,
                icon: const Icon(Icons.refresh_rounded),
              ),
              const SizedBox(width: 8),
            ],
          ),
          body: bodyContent,
        );
      },
    );
  }
}

class _BurnoutWarningBanner extends StatelessWidget {
  const _BurnoutWarningBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.loss.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.loss.withValues(alpha: 0.7)),
      ),
      child: Row(
        children: const [
          Icon(Icons.warning_amber_rounded, color: AppColors.loss),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Perdegimas! Dėl kritiškai žemos energijos (< 20%) šiame ketvirtyje gavote tik 1 veiksmų tašką vietoj 3. Pasirinkite poilsį, kad atgautumėte jėgas.',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PendingLifeEventBanner extends StatelessWidget {
  const _PendingLifeEventBanner({
    required this.title,
    required this.onOpen,
  });

  final String title;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.purple.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.purple.withValues(alpha: 0.6)),
      ),
      child: Row(
        children: [
          const Icon(Icons.lock_clock_rounded, color: AppColors.purple),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Laukia sprendimo: $title',
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
            onPressed: onOpen,
            style: FilledButton.styleFrom(backgroundColor: AppColors.purple),
            child: const Text('Atidaryti'),
          ),
        ],
      ),
    );
  }
}

class _AssetsSection extends StatelessWidget {
  const _AssetsSection({
    required this.controller,
    required this.canTrade,
  });

  final GameController controller;
  final bool canTrade;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Turto klasės (spauskite grafikui)',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 16,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 10),
        for (final asset in controller.assets) ...[
          AssetCard(
            asset: asset,
            holding: controller.player.holdings[asset.id],
            canTrade: canTrade,
            onShowChart: () => showAssetChartDialog(
              context: context,
              asset: asset,
            ),
            onBuySpot: () => showSpotBuyDialog(
              context: context,
              controller: controller,
              asset: asset,
            ),
            onSellSpot: () => showSpotSellDialog(
              context: context,
              controller: controller,
              asset: asset,
            ),
            onOpenFutures: () => showOpenFuturesDialog(
              context: context,
              controller: controller,
              asset: asset,
            ),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}

class _FuturesSection extends StatelessWidget {
  const _FuturesSection({
    required this.controller,
    required this.canTrade,
  });

  final GameController controller;
  final bool canTrade;

  @override
  Widget build(BuildContext context) {
    final positions = controller.player.futuresPositions;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Aktyvios Futures pozicijos (${positions.length})',
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 16,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 10),
        if (positions.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(
                children: const [
                  Icon(Icons.candlestick_chart_rounded,
                      color: AppColors.textSecondary),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Šiuo metu neturite atidarytų Futures pozicijų. Pasirinkite „Futures“ prie bet kurio turto, kad atidarytumėte svertinę poziciją.',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          )
        else
          for (final position in positions) ...[
            FuturesPositionCard(
              position: position,
              currentPrice:
                  controller.assetById(position.assetId)?.price ??
                      position.entryPrice,
              canClose: canTrade,
              onClosePosition: () {
                final err =
                    controller.closeFuturesPosition(positionId: position.id);
                if (err != null) {
                  ScaffoldMessenger.of(context)
                      .showSnackBar(SnackBar(content: Text(err)));
                }
              },
            ),
            const SizedBox(height: 10),
          ],
      ],
    );
  }
}

class _QuarterSummaryBanner extends StatelessWidget {
  const _QuarterSummaryBanner({required this.summary});

  final QuarterSummary summary;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Wrap(
        spacing: 14,
        runSpacing: 4,
        children: [
          Text(
            'Ketvirčio #${summary.resolvedQuarter} suvestinė:',
            style: const TextStyle(
              color: AppColors.accent,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
          Text(
            'Pasyvios pajamos: +${Formatters.eur(summary.passiveIncomeReceived)}',
            style: const TextStyle(color: AppColors.profit, fontSize: 12),
          ),
          if (summary.loanPaymentsPaid > 0)
            Text(
              'Paskolų palūkanos: -${Formatters.eur(summary.loanPaymentsPaid)}',
              style: const TextStyle(color: AppColors.warning, fontSize: 12),
            ),
          if (summary.emergencyLoanTaken > 0)
            Text(
              'Greitoji paskola (18%): +${Formatters.eur(summary.emergencyLoanTaken)}',
              style: const TextStyle(
                color: AppColors.loss,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
          if (summary.burnoutTriggered)
            const Text(
              'Perdegimas: tik 1 veiksmas',
              style: TextStyle(
                color: AppColors.loss,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
          if (summary.fundingFeesPaid > 0)
            Text(
              'Funding: -${Formatters.eur(summary.fundingFeesPaid)}',
              style: const TextStyle(color: AppColors.warning, fontSize: 12),
            ),
          if (summary.liquidatedCount > 0)
            Text(
              'Likviduota pozicijų: ${summary.liquidatedCount}',
              style: const TextStyle(
                color: AppColors.loss,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
          if (summary.taxPaid > 0)
            Text(
              'Q4 pelno mokestis (15%): -${Formatters.eur(summary.taxPaid)}',
              style: const TextStyle(color: AppColors.warning, fontSize: 12),
            ),
          if (summary.inflationApplied)
            const Text(
              'Q4 infliacija: išlaidos +4%',
              style: TextStyle(color: AppColors.warning, fontSize: 12),
            ),
        ],
      ),
    );
  }
}

class _GameOverBanner extends StatelessWidget {
  const _GameOverBanner({
    required this.player,
    required this.onRestart,
  });

  final PlayerState player;
  final VoidCallback onRestart;

  @override
  Widget build(BuildContext context) {
    final isWin = player.status == GameStatus.won;
    final color = isWin ? AppColors.profit : AppColors.loss;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color, width: 1.5),
      ),
      child: Wrap(
        spacing: 12,
        runSpacing: 12,
        crossAxisAlignment: WrapCrossAlignment.center,
        alignment: WrapAlignment.spaceBetween,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                isWin
                    ? Icons.emoji_events_rounded
                    : Icons.warning_amber_rounded,
                color: color,
                size: 32,
              ),
              const SizedBox(width: 12),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isWin
                          ? 'PERGALĖ – IŠĖJOTE Į PENSIJĄ!'
                          : 'ŽAIDIMAS BAIGTAS',
                      style: TextStyle(
                        color: color,
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      player.gameOverReason.descriptionLt,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          FilledButton(
            onPressed: onRestart,
            style: FilledButton.styleFrom(backgroundColor: color),
            child: const Text('Žaisti dar kartą'),
          ),
        ],
      ),
    );
  }
}

class _BottomActionBar extends StatelessWidget {
  const _BottomActionBar({required this.controller});

  final GameController controller;

  @override
  Widget build(BuildContext context) {
    final player = controller.player;
    final lockedByLifeEvent = player.hasPendingLifeEvent;

    final VoidCallback? onPressed = player.isGameOver
        ? () => controller.resetGame()
        : (lockedByLifeEvent ? null : controller.nextQuarter);

    final label = player.isGameOver
        ? 'Pradėti naują žaidimą'
        : (lockedByLifeEvent
            ? 'Pasirinkite sprendimą gyvenimo įvykyje'
            : 'Kitas ketvirtis (M${player.currentYear} Q${player.quarterInYear} →)');

    final icon = player.isGameOver
        ? Icons.replay_rounded
        : (lockedByLifeEvent
            ? Icons.lock_rounded
            : Icons.fast_forward_rounded);

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SizedBox(
        width: double.infinity,
        height: 50,
        child: FilledButton.icon(
          onPressed: onPressed,
          icon: Icon(icon),
          label: Text(
            label,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }
}
