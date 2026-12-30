import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../engine/trading_engine.dart';
import '../models/models.dart';
import '../services/sound_service.dart';
import '../services/update_service.dart';
import 'app_theme.dart';
import 'formatters.dart';
import 'live_chart_painter.dart';
import 'update_dialog.dart';
import 'widgets/end_game_overlay.dart';

/// Main futuristic OLED arcade trading screen driven at 60 FPS via a Flutter Ticker.
class GameScreen extends StatefulWidget {
  const GameScreen({
    super.key,
    required this.engine,
    this.soundService,
    this.autoStartTicker = true,
    this.checkUpdatesOnStart = true,
    this.updateService = const UpdateService(),
  });

  final TradingEngine engine;

  /// Optional procedural sound & haptic service (created internally if omitted).
  final SoundService? soundService;

  /// Automatically starts the 60 FPS price simulation ticker when mounted.
  final bool autoStartTicker;

  /// Whether to silently check GitHub Releases for a newer version once on launch.
  final bool checkUpdatesOnStart;

  /// Service used to check for newer GitHub Releases.
  final UpdateService updateService;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  late final SoundService _soundService;
  late final bool _ownsSoundService;
  Duration _lastElapsed = Duration.zero;

  int _lastSeenTradesCount = 0;
  bool _hadOpenPosition = false;
  GamePhase _lastSeenPhase = GamePhase.playing;
  MarketEventType? _lastSeenEventType;
  double _lastSeenEventRemaining = 0.0;
  int _floatingToastId = 0;
  String? _floatingToastText;
  Color? _floatingToastColor;
  Timer? _toastTimer;
  bool _hasCheckedUpdates = false;

  @override
  void initState() {
    super.initState();
    _ownsSoundService = widget.soundService == null;
    _soundService = widget.soundService ?? SoundService();
    if (_ownsSoundService) {
      unawaited(_soundService.loadMuteState());
    }

    final initialState = widget.engine.state;
    _lastSeenTradesCount = initialState.tradesCount;
    _hadOpenPosition = initialState.hasOpenPosition;
    _lastSeenPhase = initialState.phase;
    _lastSeenEventType = initialState.activeEvent?.type;
    _lastSeenEventRemaining = initialState.activeEvent?.remainingSeconds ?? 0.0;

    widget.engine.addListener(_handleEngineUpdate);
    _ticker = createTicker(_onTick);
    if (widget.autoStartTicker) {
      _ticker.start();
    }
    if (widget.checkUpdatesOnStart && !_hasCheckedUpdates) {
      _hasCheckedUpdates = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        unawaited(_checkForUpdates());
      });
    }
  }

  Future<void> _checkForUpdates() async {
    final updateInfo = await widget.updateService.checkForUpdate();
    if (updateInfo == null || !mounted) return;
    await showUpdateDialog(context: context, info: updateInfo);
  }

  void _handleEngineUpdate() {
    final state = widget.engine.state;

    // 1. Trade opened (LONG / SHORT)
    if (!_hadOpenPosition && state.hasOpenPosition) {
      unawaited(_soundService.playTradeOpen());
    }
    _hadOpenPosition = state.hasOpenPosition;

    // 2. Dynamic market event appeared
    final activeEvent = state.activeEvent;
    if (activeEvent != null &&
        (_lastSeenEventType != activeEvent.type ||
            activeEvent.remainingSeconds > _lastSeenEventRemaining + 0.5)) {
      unawaited(_soundService.playNewsAlert());
    }
    _lastSeenEventType = activeEvent?.type;
    _lastSeenEventRemaining = activeEvent?.remainingSeconds ?? 0.0;

    // 3. Millionaire victory fanfare
    final justWon =
        _lastSeenPhase != GamePhase.won && state.phase == GamePhase.won;
    if (justWon) {
      unawaited(_soundService.playVictory());
    }

    // 4. Trade closed (profit / loss) or liquidation (isolated / full)
    var playedLiquidation = false;
    if (state.tradesCount > _lastSeenTradesCount) {
      _lastSeenTradesCount = state.tradesCount;
      final pnl = state.lastClosedPnl;
      if (pnl != null) {
        if (state.lastClosedWasLiquidated) {
          playedLiquidation = true;
          if (!justWon) {
            unawaited(_soundService.playLiquidation());
          }
          if (mounted) {
            _triggerFloatingToast(
              'LIKVIDUOTA ${Formatters.eur(pnl)} 💀',
              AppColors.loss,
            );
          }
        } else if (pnl > 0) {
          if (!justWon) {
            unawaited(_soundService.playProfit(winStreak: state.winStreak));
          }
          if (mounted) {
            final fireSuffix = state.winStreak >= 2
                ? ' 🔥 x${state.winStreak}'
                : '';
            _triggerFloatingToast(
              '${Formatters.eur(pnl, showSign: true)}$fireSuffix',
              AppColors.profit,
            );
          }
        } else {
          if (!justWon) {
            unawaited(_soundService.playLoss());
          }
          if (mounted) {
            _triggerFloatingToast(
              Formatters.eur(pnl, showSign: true),
              AppColors.loss,
            );
          }
        }
      }
    } else if (state.tradesCount < _lastSeenTradesCount) {
      _lastSeenTradesCount = state.tradesCount;
    }

    if (!playedLiquidation &&
        _lastSeenPhase != GamePhase.liquidated &&
        state.phase == GamePhase.liquidated) {
      unawaited(_soundService.playLiquidation());
    }

    _lastSeenPhase = state.phase;
  }

  void _triggerFloatingToast(String text, Color color) {
    _toastTimer?.cancel();
    setState(() {
      _floatingToastId += 1;
      _floatingToastText = text;
      _floatingToastColor = color;
    });
    _toastTimer = Timer(const Duration(milliseconds: 1200), () {
      if (!mounted) return;
      setState(() {
        _floatingToastText = null;
        _floatingToastColor = null;
      });
    });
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
    _toastTimer?.cancel();
    widget.engine.removeListener(_handleEngineUpdate);
    _ticker.dispose();
    if (_ownsSoundService) {
      _soundService.dispose();
    }
    super.dispose();
  }

  void _handleReset() {
    _toastTimer?.cancel();
    _lastElapsed = Duration.zero;
    _lastSeenTradesCount = 0;
    _hadOpenPosition = false;
    _lastSeenPhase = GamePhase.playing;
    _lastSeenEventType = null;
    _lastSeenEventRemaining = 0.0;
    setState(() {
      _floatingToastText = null;
      _floatingToastColor = null;
    });
    widget.engine.resetSession();
  }

  @override
  Widget build(BuildContext context) {
    final engine = widget.engine;

    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[engine, _soundService]),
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
                    // TOP HUD BAR (Balance, Streak, Speed 0.5x/1x/2x, Mute, Timer, Progress)
                    _TopArcadeHud(
                      state: state,
                      isLowTime: isLowTime,
                      isMuted: _soundService.isMuted,
                      onSelectSpeed: engine.selectSpeed,
                      onToggleMute: () => unawaited(_soundService.toggleMute()),
                      onReset: _handleReset,
                    ),

                    // MARKET NEWS FLASH BAR (when event active)
                    if (state.activeEvent != null)
                      _MarketEventFlashBar(event: state.activeEvent!),

                    // CENTER LIVE NEON CHART + EMA(20) + RECENT TRADES + FLOATING TOAST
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
                                    emaPrices: state.emaHistory,
                                    currentPrice: state.currentPrice,
                                    openPosition: state.openPosition,
                                  ),
                                ),
                              ),

                              // Top-left Live PnL Badge or Price + EMA legend
                              Positioned(
                                left: 10,
                                top: 8,
                                child: state.hasOpenPosition
                                    ? _LivePnlOverlayBadge(
                                        position: state.openPosition!,
                                        pnl: pnl,
                                        roi: roi,
                                        pnlColor: pnlColor,
                                      )
                                    : _PriceAndEmaBadge(
                                        price: state.currentPrice,
                                      ),
                              ),

                              // Top-right mini recentTrades strip (last 4 closed trades)
                              if (state.recentTrades.isNotEmpty)
                                Positioned(
                                  right: 84,
                                  top: 8,
                                  child: _RecentTradesStrip(
                                    trades: state.recentTrades,
                                  ),
                                ),

                              // Rising & fading floating feedback toast on trade close / liquidation
                              if (_floatingToastText != null)
                                Center(
                                  child: IgnorePointer(
                                    child: TweenAnimationBuilder<double>(
                                      key: ValueKey<int>(_floatingToastId),
                                      tween:
                                          Tween<double>(begin: 0.0, end: 1.0),
                                      duration:
                                          const Duration(milliseconds: 1150),
                                      curve: Curves.easeOutCubic,
                                      builder: (context, t, child) {
                                        final opacity = t < 0.7
                                            ? 1.0
                                            : ((1.0 - t) / 0.3).clamp(0.0, 1.0);
                                        return Transform.translate(
                                          offset: Offset(0, -34.0 * t),
                                          child: Opacity(
                                            opacity: opacity,
                                            child: child,
                                          ),
                                        );
                                      },
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 18,
                                          vertical: 9,
                                        ),
                                        decoration: BoxDecoration(
                                          color: const Color(0xEB050811),
                                          borderRadius:
                                              BorderRadius.circular(14),
                                          border: Border.all(
                                            color: _floatingToastColor ??
                                                AppColors.profit,
                                            width: 2.0,
                                          ),
                                          boxShadow: [
                                            BoxShadow(
                                              color: (_floatingToastColor ??
                                                      AppColors.profit)
                                                  .withValues(alpha: 0.45),
                                              blurRadius: 18,
                                            ),
                                          ],
                                        ),
                                        child: Text(
                                          _floatingToastText!,
                                          style: TextStyle(
                                            color: _floatingToastColor ??
                                                AppColors.profit,
                                            fontSize: 22,
                                            fontWeight: FontWeight.w900,
                                          ),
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

                    // BOTTOM ARCADE CONTROLS (Leverage + Bet Size + LONG/SHORT or CLOSE)
                    _BottomTradeControls(
                      state: state,
                      onSelectLeverage: engine.selectLeverage,
                      onSelectBetPercent: engine.selectBetPercent,
                      onOpenLong: () => engine.openPosition(PositionSide.long),
                      onOpenShort: () =>
                          engine.openPosition(PositionSide.short),
                      onClosePosition: engine.closePosition,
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
    required this.isMuted,
    required this.onSelectSpeed,
    required this.onToggleMute,
    required this.onReset,
  });

  final GameState state;
  final bool isLowTime;
  final bool isMuted;
  final ValueChanged<double> onSelectSpeed;
  final VoidCallback onToggleMute;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final timerColor = isLowTime ? AppColors.loss : AppColors.cyan;
    final equityColor = state.liveEquity >= state.balance
        ? AppColors.profit
        : AppColors.loss;

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 9),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              // Balance + Streak Fire Pill + Record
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
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.8,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'Rekordas: ${Formatters.eur(state.bestBalance)}',
                            style: const TextStyle(
                              color: AppColors.gold,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              Formatters.eur(state.liveEquity),
                              style: TextStyle(
                                color: state.hasOpenPosition
                                    ? equityColor
                                    : AppColors.textPrimary,
                                fontSize: 24,
                                fontWeight: FontWeight.w900,
                                height: 1.05,
                              ),
                            ),
                          ),
                        ),
                        if (state.winStreak >= 2) ...[
                          const SizedBox(width: 8),
                          Tooltip(
                            message:
                                'Pergalių serija: +${(state.currentStreakBonusRate * 100).round()}% pelno bonusas!',
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.gold.withValues(alpha: 0.20),
                                borderRadius: BorderRadius.circular(9),
                                border: Border.all(color: AppColors.gold),
                                boxShadow: [
                                  BoxShadow(
                                    color:
                                        AppColors.gold.withValues(alpha: 0.35),
                                    blurRadius: 10,
                                  ),
                                ],
                              ),
                              child: Text(
                                '🔥 x${state.winStreak}',
                                style: const TextStyle(
                                  color: AppColors.gold,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),

              // Countdown Timer
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(
                  color: timerColor.withValues(alpha: isLowTime ? 0.22 : 0.12),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: timerColor,
                    width: isLowTime ? 1.8 : 1.1,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.timer_rounded, size: 15, color: timerColor),
                    const SizedBox(width: 4),
                    Text(
                      Formatters.timer(state.remainingSeconds),
                      style: TextStyle(
                        color: timerColor,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w900,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Iš naujo',
                onPressed: onReset,
                visualDensity: VisualDensity.compact,
                icon: const Icon(
                  Icons.refresh_rounded,
                  color: AppColors.textSecondary,
                  size: 20,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),

          // Compact Speed Selector [ 0.5x | 1x | 2x ] + Sound Mute Toggle + Millionaire progress
          Row(
            children: [
              _SpeedSegmentedControl(
                selectedSpeed: state.speedMultiplier,
                onSelect: onSelectSpeed,
              ),
              const SizedBox(width: 6),
              _SoundMuteButton(
                isMuted: isMuted,
                onToggle: onToggleMute,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Tikslas: 1 000 000 €',
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Text(
                          '${(state.millionaireProgress * 100.0).toStringAsFixed(2)}%',
                          style: const TextStyle(
                            color: AppColors.gold,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(5),
                      child: LinearProgressIndicator(
                        value: state.millionaireProgress,
                        minHeight: 6,
                        backgroundColor: AppColors.surfaceElevated,
                        valueColor:
                            const AlwaysStoppedAnimation<Color>(AppColors.gold),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SoundMuteButton extends StatelessWidget {
  const _SoundMuteButton({
    required this.isMuted,
    required this.onToggle,
  });

  final bool isMuted;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final activeColor = isMuted ? AppColors.textSecondary : AppColors.cyan;
    return Tooltip(
      message: isMuted ? 'Įjungti garsą' : 'Išjungti garsą',
      child: InkWell(
        key: const Key('sound_mute_button'),
        borderRadius: BorderRadius.circular(9),
        onTap: onToggle,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
          decoration: BoxDecoration(
            color: isMuted
                ? AppColors.surfaceElevated
                : AppColors.cyan.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(9),
            border: Border.all(
              color: isMuted
                  ? AppColors.border
                  : AppColors.cyan.withValues(alpha: 0.85),
            ),
            boxShadow: isMuted
                ? null
                : [
                    BoxShadow(
                      color: AppColors.cyan.withValues(alpha: 0.25),
                      blurRadius: 8,
                    ),
                  ],
          ),
          child: Icon(
            isMuted ? Icons.volume_off : Icons.volume_up,
            size: 16,
            color: activeColor,
          ),
        ),
      ),
    );
  }
}

class _SpeedSegmentedControl extends StatelessWidget {
  const _SpeedSegmentedControl({
    required this.selectedSpeed,
    required this.onSelect,
  });

  final double selectedSpeed;
  final ValueChanged<double> onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final speed in TradingEngine.allowedSpeeds)
            InkWell(
              onTap: () => onSelect(speed),
              borderRadius: BorderRadius.circular(7),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                decoration: BoxDecoration(
                  color: selectedSpeed == speed
                      ? AppColors.cyan.withValues(alpha: 0.24)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Text(
                  speed == 0.5 ? '0.5x' : '${speed.toInt()}x',
                  style: TextStyle(
                    color: selectedSpeed == speed
                        ? AppColors.cyan
                        : AppColors.textSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _LivePnlOverlayBadge extends StatelessWidget {
  const _LivePnlOverlayBadge({
    required this.position,
    required this.pnl,
    required this.roi,
    required this.pnlColor,
  });

  final TradePosition position;
  final double pnl;
  final double roi;
  final Color pnlColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xE6050811),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: pnlColor, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: pnlColor.withValues(alpha: 0.30),
            blurRadius: 12,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '${position.side.displayNameLt} • ${position.leverage}x • ${(position.betPercent * 100).round()}%',
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 10,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            '${Formatters.eur(pnl, showSign: true)} (${Formatters.signedPercent(roi)})',
            style: TextStyle(
              color: pnlColor,
              fontSize: 16,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}

class _PriceAndEmaBadge extends StatelessWidget {
  const _PriceAndEmaBadge({required this.price});

  final double price;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xCC050811),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'BTC/USD ${Formatters.usdPrice(price)}',
            style: const TextStyle(
              color: AppColors.cyan,
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(width: 8),
          Container(
            width: 8,
            height: 2.5,
            color: AppColors.gold.withValues(alpha: 0.8),
          ),
          const SizedBox(width: 3),
          const Text(
            'EMA',
            style: TextStyle(
              color: AppColors.gold,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _RecentTradesStrip extends StatelessWidget {
  const _RecentTradesStrip({required this.trades});

  final List<RecentTrade> trades;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 4,
      children: [
        for (final trade in trades)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
            decoration: BoxDecoration(
              color: (trade.isProfit ? AppColors.profit : AppColors.loss)
                  .withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: (trade.isProfit ? AppColors.profit : AppColors.loss)
                    .withValues(alpha: 0.65),
              ),
            ),
            child: Text(
              trade.wasLiquidated
                  ? 'LIQ'
                  : Formatters.signedPercent(trade.roiPercent),
              style: TextStyle(
                color: trade.isProfit ? AppColors.profit : AppColors.loss,
                fontSize: 10,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
      ],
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
      margin: const EdgeInsets.fromLTRB(10, 6, 10, 0),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: accent, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: 0.30),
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
                fontSize: 13.5,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.4,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${event.remainingSeconds.ceil()}s',
            style: TextStyle(
              color: accent.withValues(alpha: 0.85),
              fontSize: 11.5,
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
    required this.onSelectBetPercent,
    required this.onOpenLong,
    required this.onOpenShort,
    required this.onClosePosition,
  });

  final GameState state;
  final ValueChanged<int> onSelectLeverage;
  final ValueChanged<double> onSelectBetPercent;
  final VoidCallback onOpenLong;
  final VoidCallback onOpenShort;
  final VoidCallback onClosePosition;

  @override
  Widget build(BuildContext context) {
    final hasPos = state.hasOpenPosition;
    final pnl = state.unrealizedPnl;
    final closeColor = pnl >= 0 ? AppColors.profit : AppColors.loss;
    final controlsEnabled = !hasPos && !state.isGameOver;

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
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
              // Row 1: Leverage selector [ 1x ] [ 5x ] [ 20x ] [ 50x ]
              Row(
                children: [
                  const SizedBox(
                    width: 58,
                    child: Text(
                      'SVERTAS:',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  for (final lev in TradingEngine.allowedLeverages)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2.5),
                        child: _SelectChipButton(
                          label: '${lev}x',
                          selected: state.selectedLeverage == lev,
                          enabled: controlsEnabled,
                          accent: lev >= 20 ? AppColors.gold : AppColors.cyan,
                          onTap: () => onSelectLeverage(lev),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),

              // Row 2: Bet Size selector Dydis: [ 25% ] [ 50% ] [ 100% ]
              Row(
                children: [
                  const SizedBox(
                    width: 58,
                    child: Text(
                      'DYDIS:',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  for (final pct in TradingEngine.allowedBetPercents)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2.5),
                        child: _SelectChipButton(
                          label: '${(pct * 100).round()}%',
                          selected: state.betPercent == pct,
                          enabled: controlsEnabled,
                          accent: pct >= 1.0 ? AppColors.loss : AppColors.profit,
                          onTap: () => onSelectBetPercent(pct),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),

              // Row 3: Big Thumb-Friendly Action Buttons
              if (!hasPos)
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 54,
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
                        height: 54,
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
                  height: 54,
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

class _SelectChipButton extends StatelessWidget {
  const _SelectChipButton({
    required this.label,
    required this.selected,
    required this.enabled,
    required this.accent,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool enabled;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled ? 1.0 : 0.45,
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(9),
        child: Container(
          height: 32,
          decoration: BoxDecoration(
            color: selected
                ? accent.withValues(alpha: 0.22)
                : AppColors.surfaceElevated,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(
              color: selected ? accent : AppColors.border,
              width: selected ? 1.8 : 1.0,
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              color: selected ? accent : AppColors.textPrimary,
              fontSize: 12.5,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
      ),
    );
  }
}
