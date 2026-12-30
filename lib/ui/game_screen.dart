import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../engine/trading_engine.dart';
import '../models/models.dart';
import 'app_theme.dart';
import 'formatters.dart';
import 'live_chart_painter.dart';
import 'widgets/end_game_overlay.dart';

/// Main futuristic OLED arcade trading screen driven at 60 FPS via a Flutter Ticker.
class GameScreen extends StatefulWidget {
  const GameScreen({
    super.key,
    required this.engine,
    this.autoStartTicker = true,
  });

  final TradingEngine engine;

  /// Automatically starts the 60 FPS price simulation ticker when mounted.
  final bool autoStartTicker;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  Duration _lastElapsed = Duration.zero;

  double? _flashClosedPnl;
  Timer? _flashTimer;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
    if (widget.autoStartTicker) {
      _ticker.start();
    }
  }

  void _onTick(Duration elapsed) {
    if (_lastElapsed == Duration.zero) {
      _lastElapsed = elapsed;
      return;
    }
    final dtSeconds = (elapsed - _lastElapsed).inMicroseconds / 1000000.0;
    _lastElapsed = elapsed;
    if (dtSeconds > 0 && !widget.engine.state.isGameOver) {
      widget.engine.step(dtSeconds);
    }
  }

  @override
  void dispose() {
    _flashTimer?.cancel();
    _ticker.dispose();
    super.dispose();
  }

  void _handleClosePosition() {
    final realized = widget.engine.closePosition();
    if (realized == null) return;
    _flashTimer?.cancel();
    setState(() => _flashClosedPnl = realized);
    _flashTimer = Timer(const Duration(milliseconds: 1400), () {
      if (!mounted) return;
      setState(() => _flashClosedPnl = null);
    });
  }

  void _handleReset() {
    _flashTimer?.cancel();
    _lastElapsed = Duration.zero;
    setState(() => _flashClosedPnl = null);
    widget.engine.resetSession();
  }

  @override
  Widget build(BuildContext context) {
    final engine = widget.engine;

    return ListenableBuilder(
      listenable: engine,
      builder: (context, _) {
        final state = engine.state;
        final isLowTime = state.remainingSeconds <= 20.0;
        final pnl = state.unrealizedPnl;
        final roi = state.unrealizedRoiPercent;
        final pnlColor = pnl >= 0 ? AppColors.profit : AppColors.loss;

        return Scaffold(
          body: SafeArea(
            child: Stack(
              children: [
                Column(
                  children: [
                    // TOP HUD BAR
                    _TopArcadeHud(
                      state: state,
                      isLowTime: isLowTime,
                      onReset: _handleReset,
                    ),

                    // MARKET NEWS FLASH BAR (when event active)
                    if (state.activeEvent != null)
                      _MarketEventFlashBar(event: state.activeEvent!),

                    // CENTER LIVE NEON CHART
                    Expanded(
                      child: Container(
                        margin: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                        decoration: BoxDecoration(
                          color: const Color(0xFF070C18),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: state.activeEvent != null
                                ? Color(state.activeEvent!.accentColorHex)
                                    .withValues(alpha: 0.75)
                                : AppColors.border,
                            width: state.activeEvent != null ? 1.8 : 1.1,
                          ),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(15),
                          child: Stack(
                            children: [
                              Positioned.fill(
                                child: CustomPaint(
                                  painter: LiveChartPainter(
                                    prices: state.priceHistory,
                                    currentPrice: state.currentPrice,
                                    openPosition: state.openPosition,
                                  ),
                                ),
                              ),

                              // Top-left Live PnL Badge when position is open
                              if (state.hasOpenPosition)
                                Positioned(
                                  left: 12,
                                  top: 10,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 7,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xE6050811),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: pnlColor,
                                        width: 1.6,
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color:
                                              pnlColor.withValues(alpha: 0.35),
                                          blurRadius: 14,
                                        ),
                                      ],
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          '${state.openPosition!.side.displayNameLt}  •  ${state.openPosition!.leverage}x',
                                          style: const TextStyle(
                                            color: AppColors.textSecondary,
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        Text(
                                          '${Formatters.eur(pnl, showSign: true)} (${Formatters.signedPercent(roi)})',
                                          style: TextStyle(
                                            color: pnlColor,
                                            fontSize: 18,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                )
                              else
                                Positioned(
                                  left: 12,
                                  top: 10,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xCC050811),
                                      borderRadius: BorderRadius.circular(9),
                                      border:
                                          Border.all(color: AppColors.border),
                                    ),
                                    child: Text(
                                      'BTC / USD  •  ${Formatters.usdPrice(state.currentPrice)}',
                                      style: const TextStyle(
                                        color: AppColors.cyan,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ),

                              // Realized PnL Flash overlay on trade close
                              if (_flashClosedPnl != null)
                                Center(
                                  child: IgnorePointer(
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 20,
                                        vertical: 10,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xEB050811),
                                        borderRadius: BorderRadius.circular(16),
                                        border: Border.all(
                                          color: _flashClosedPnl! >= 0
                                              ? AppColors.profit
                                              : AppColors.loss,
                                          width: 2.0,
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: (_flashClosedPnl! >= 0
                                                    ? AppColors.profit
                                                    : AppColors.loss)
                                                .withValues(alpha: 0.45),
                                            blurRadius: 20,
                                          ),
                                        ],
                                      ),
                                      child: Text(
                                        Formatters.eur(
                                          _flashClosedPnl!,
                                          showSign: true,
                                        ),
                                        style: TextStyle(
                                          color: _flashClosedPnl! >= 0
                                              ? AppColors.profit
                                              : AppColors.loss,
                                          fontSize: 28,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),

                    // BOTTOM ARCADE CONTROLS (Leverage + LONG/SHORT or CLOSE)
                    _BottomTradeControls(
                      state: state,
                      onSelectLeverage: engine.selectLeverage,
                      onOpenLong: () => engine.openPosition(PositionSide.long),
                      onOpenShort: () =>
                          engine.openPosition(PositionSide.short),
                      onClosePosition: _handleClosePosition,
                    ),
                  ],
                ),

                if (state.isGameOver)
                  EndGameOverlay(
                    state: state,
                    onPlayAgain: _handleReset,
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _TopArcadeHud extends StatelessWidget {
  const _TopArcadeHud({
    required this.state,
    required this.isLowTime,
    required this.onReset,
  });

  final GameState state;
  final bool isLowTime;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final timerColor = isLowTime ? AppColors.loss : AppColors.cyan;
    final equityColor = state.liveEquity >= state.balance
        ? AppColors.profit
        : AppColors.loss;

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
              // Balance + Record
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text(
                          'KRIPTO BANGA',
                          style: TextStyle(
                            color: AppColors.cyan,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.9,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            'Rekordas: ${Formatters.eur(state.bestBalance)}',
                            style: const TextStyle(
                              color: AppColors.gold,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        Formatters.eur(state.liveEquity),
                        style: TextStyle(
                          color: state.hasOpenPosition
                              ? equityColor
                              : AppColors.textPrimary,
                          fontSize: 26,
                          fontWeight: FontWeight.w900,
                          height: 1.05,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),

              // Countdown Timer
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: timerColor.withValues(alpha: isLowTime ? 0.22 : 0.12),
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(
                    color: timerColor,
                    width: isLowTime ? 1.8 : 1.1,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.timer_rounded, size: 16, color: timerColor),
                    const SizedBox(width: 5),
                    Text(
                      Formatters.timer(state.remainingSeconds),
                      style: TextStyle(
                        color: timerColor,
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),

              // Reset button
              IconButton(
                tooltip: 'Iš naujo',
                onPressed: onReset,
                icon: const Icon(
                  Icons.refresh_rounded,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Progress bar to 1,000,000 €
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Tikslas: 1 000 000 €',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text(
                '${(state.millionaireProgress * 100.0).toStringAsFixed(2)}%',
                style: const TextStyle(
                  color: AppColors.gold,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: LinearProgressIndicator(
              value: state.millionaireProgress,
              minHeight: 7,
              backgroundColor: AppColors.surfaceElevated,
              valueColor: const AlwaysStoppedAnimation<Color>(AppColors.gold),
            ),
          ),
        ],
      ),
    );
  }
}

class _MarketEventFlashBar extends StatelessWidget {
  const _MarketEventFlashBar({required this.event});

  final MarketEvent event;

  @override
  Widget build(BuildContext context) {
    final accent = Color(event.accentColorHex);
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(10, 8, 10, 0),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: accent, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: 0.3),
            blurRadius: 12,
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Flexible(
            child: Text(
              event.headlineLt,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: accent,
                fontSize: 14,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.5,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${event.remainingSeconds.ceil()}s',
            style: TextStyle(
              color: accent.withValues(alpha: 0.85),
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _BottomTradeControls extends StatelessWidget {
  const _BottomTradeControls({
    required this.state,
    required this.onSelectLeverage,
    required this.onOpenLong,
    required this.onOpenShort,
    required this.onClosePosition,
  });

  final GameState state;
  final ValueChanged<int> onSelectLeverage;
  final VoidCallback onOpenLong;
  final VoidCallback onOpenShort;
  final VoidCallback onClosePosition;

  @override
  Widget build(BuildContext context) {
    final hasPos = state.hasOpenPosition;
    final pnl = state.unrealizedPnl;
    final closeColor = pnl >= 0 ? AppColors.profit : AppColors.loss;

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 14),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Leverage selector row: [1x] [5x] [20x] [50x]
              Row(
                children: [
                  const Text(
                    'SVERTAS:',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(width: 8),
                  for (final lev in TradingEngine.allowedLeverages) ...[
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: _LeverageButton(
                          leverage: lev,
                          selected: state.selectedLeverage == lev,
                          enabled: !hasPos && !state.isGameOver,
                          onTap: () => onSelectLeverage(lev),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 10),

              // Big Thumb-Friendly Action Buttons
              if (!hasPos)
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 58,
                        child: FilledButton(
                          onPressed: state.isGameOver ? null : onOpenLong,
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.profit,
                            foregroundColor: const Color(0xFF04140B),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: const FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              'LONG (KILS ▲)',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.4,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SizedBox(
                        height: 58,
                        child: FilledButton(
                          onPressed: state.isGameOver ? null : onOpenShort,
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.loss,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: const FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              'SHORT (KRIS ▼)',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.4,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                )
              else
                SizedBox(
                  width: double.infinity,
                  height: 58,
                  child: FilledButton(
                    onPressed: state.isGameOver ? null : onClosePosition,
                    style: FilledButton.styleFrom(
                      backgroundColor: closeColor,
                      foregroundColor: pnl >= 0
                          ? const Color(0xFF04140B)
                          : Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'UŽDARYTI SANDORĮ (${Formatters.eur(pnl, showSign: true)})',
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LeverageButton extends StatelessWidget {
  const _LeverageButton({
    required this.leverage,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final int leverage;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = leverage >= 20 ? AppColors.gold : AppColors.cyan;

    return Opacity(
      opacity: enabled ? 1.0 : 0.45,
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          height: 36,
          decoration: BoxDecoration(
            color: selected
                ? accent.withValues(alpha: 0.22)
                : AppColors.surfaceElevated,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? accent : AppColors.border,
              width: selected ? 1.8 : 1.0,
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            '${leverage}x',
            style: TextStyle(
              color: selected ? accent : AppColors.textPrimary,
              fontSize: 13,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
      ),
    );
  }
}
