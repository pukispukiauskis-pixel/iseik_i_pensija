import 'package:material_ui/material_ui.dart';

import '../engine/game_controller.dart';
import 'app_theme.dart';
import 'dashboard_screen.dart';
import 'formatters.dart';
import 'widgets/city_hud_bar.dart';
import 'widgets/city_location_sheets.dart';
import 'widgets/city_map_canvas.dart';
import 'widgets/life_event_dialog.dart';
import 'widgets/macro_news_banner.dart';
import 'widgets/victory_overlay.dart';

/// Main 2D Futuristic Neon City Life simulator screen integrating the 1-3 stage
/// financial engine, character navigation, dynamic market weather, and smartphone exchange terminal.
class CityGameScreen extends StatefulWidget {
  const CityGameScreen({
    super.key,
    required this.controller,
    required this.onStartNewGameSetup,
  });

  final GameController controller;

  /// Invoked after the user confirms New Game to clear progress and return to SetupScreen.
  final VoidCallback onStartNewGameSetup;

  @override
  State<CityGameScreen> createState() => _CityGameScreenState();
}

class _CityGameScreenState extends State<CityGameScreen> {
  String? _shownPendingEventKey;
  int _walkRequestId = 0;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_handleControllerUpdate);
    _handleControllerUpdate();
  }

  @override
  void didUpdateWidget(covariant CityGameScreen oldWidget) {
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

  Future<void> _onLocationTapped(CityLocationSpec location) async {
    if (widget.controller.player.isGameOver) return;

    final alreadyHere =
        widget.controller.player.lastCityLocationId == location.id;
    final requestId = ++_walkRequestId;

    widget.controller.updateCityLocation(location.id);

    if (!alreadyHere) {
      await Future<void>.delayed(const Duration(milliseconds: 360));
    }

    if (!mounted || requestId != _walkRequestId) return;

    await showCityLocationSheet(
      context: context,
      controller: widget.controller,
      location: location,
      onOpenTerminal: _openExchangeTerminal,
      onAdvanceQuarter: _advanceQuarter,
    );
  }

  void _openExchangeTerminal() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DashboardScreen(
          controller: widget.controller,
          onConfirmedNewGame: () async {
            Navigator.of(context).pop();
            await widget.controller.resetGame();
            widget.onStartNewGameSetup();
          },
        ),
      ),
    );
  }

  void _advanceQuarter() {
    final controller = widget.controller;
    if (controller.player.isGameOver || controller.player.hasPendingLifeEvent) {
      return;
    }
    controller.nextQuarter();
    final summary = controller.player.lastQuarterSummary;
    if (summary != null && mounted && !controller.player.isGameOver) {
      final netFlow = summary.salaryReceived +
          summary.passiveIncomeReceived -
          summary.expensesPaid -
          summary.loanPaymentsPaid -
          summary.taxPaid;
      final details = <String>[
        'Sezonas #${summary.resolvedQuarter}: ${Formatters.eur(netFlow, showSign: true, decimals: 0)}',
        'Pasyvios: +${Formatters.eur(summary.passiveIncomeReceived, decimals: 0)}',
        if (summary.taxPaid > 0)
          'Q4 mokestis: -${Formatters.eur(summary.taxPaid, decimals: 0)}',
        if (summary.burnoutTriggered) 'PERDEGIMAS (1 v.t.)',
      ];
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(details.join('  •  ')),
          duration: const Duration(seconds: 3),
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
        final lockedByLifeEvent = player.hasPendingLifeEvent;

        return Scaffold(
          body: SafeArea(
            child: Stack(
              children: [
                Column(
                  children: [
                    CityHudBar(
                      controller: controller,
                      onRequestNewGame: _confirmNewGame,
                    ),

                    if (player.isBurnedOut && !player.isGameOver)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 7,
                        ),
                        color: AppColors.loss.withValues(alpha: 0.2),
                        child: const Text(
                          '⚠ PERDEGIMAS: dėl mažos energijos (< 20%) šiam ketvirčiui gavote tik 1 veiksmų tašką. Apsilankykite Parke arba Namuose!',
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),

                    if (player.currentMacroEvent != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                        child: MacroNewsBanner(event: player.currentMacroEvent!),
                      ),

                    // Interactive 2D Futuristic Neon City Map
                    Expanded(
                      child: CityMapCanvas(
                        controller: controller,
                        activeLocationId: player.lastCityLocationId,
                        onLocationSelected: _onLocationTapped,
                      ),
                    ),

                    // Bottom Control Bar
                    Container(
                      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                      decoration: const BoxDecoration(
                        color: AppColors.surface,
                        border: Border(
                          top: BorderSide(color: AppColors.border),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: SizedBox(
                              height: 48,
                              child: OutlinedButton.icon(
                                onPressed: _openExchangeTerminal,
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AppColors.accent,
                                  side: BorderSide(
                                    color:
                                        AppColors.accent.withValues(alpha: 0.7),
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                icon: const Icon(Icons.smartphone_rounded),
                                label: const Text(
                                  'Išmanusis telefonas / Birža',
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: SizedBox(
                              height: 48,
                              child: FilledButton.icon(
                                onPressed: lockedByLifeEvent
                                    ? null
                                    : _advanceQuarter,
                                style: FilledButton.styleFrom(
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                icon: Icon(
                                  lockedByLifeEvent
                                      ? Icons.lock_rounded
                                      : Icons.fast_forward_rounded,
                                ),
                                label: Text(
                                  lockedByLifeEvent
                                      ? 'Išspręskite įvykį'
                                      : 'Kitas sezonas (Ketvirtis)',
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                            ),
                          ),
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
        );
      },
    );
  }
}
