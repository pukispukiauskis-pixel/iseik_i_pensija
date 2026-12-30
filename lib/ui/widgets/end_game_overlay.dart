import 'package:material_ui/material_ui.dart';

import '../../models/run_state.dart';
import '../app_theme.dart';
import '../formatters.dart';

/// Victory ("Tu įveikei Juodąją Gulbę") or Bankruptcy end-of-run overlay with procedural emblem.
class EndGameOverlay extends StatelessWidget {
  const EndGameOverlay({
    super.key,
    required this.state,
    required this.onRestart,
  });

  final RunState state;
  final VoidCallback onRestart;

  @override
  Widget build(BuildContext context) {
    final isWin = state.phase == RunPhase.won;
    final accent = isWin ? AppColors.gold : AppColors.crimson;

    return Positioned.fill(
      child: Container(
        color: const Color(0xE6050811),
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: accent, width: 2.0),
                  boxShadow: [
                    BoxShadow(
                      color: accent.withValues(alpha: 0.35),
                      blurRadius: 32,
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 84,
                      height: 84,
                      child: CustomPaint(
                        painter: _BlackSwanEmblemPainter(accentColor: accent),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      isWin ? 'TU ĮVEIKEI JUODĄJĄ GULBĘ!' : 'BANKROTAS',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: accent,
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      isWin
                          ? 'Įveikei visus 9 raundus ir suvaldei finansinę audrą. Tavo strategija nugalėjo rinką!'
                          : 'Raunde ${state.roundNumber} / ${state.totalRounds} pritrūko ėjimų pelno tikslui pasiekti (${Formatters.eur(state.roundProfit)} / ${Formatters.eur(state.targetProfit)}).',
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
                          _StatRow(
                            label: 'Pasiektas raundas',
                            value: '${state.roundNumber} / ${state.totalRounds}',
                          ),
                          const SizedBox(height: 6),
                          _StatRow(
                            label: 'Bendras žaidimo pelnas',
                            value: Formatters.eur(state.totalRunProfit),
                            valueColor: AppColors.emerald,
                          ),
                          const SizedBox(height: 6),
                          _StatRow(
                            label: 'Sužaista ėjimų (Hands)',
                            value: '${state.handsPlayedTotal}',
                          ),
                          const SizedBox(height: 6),
                          _StatRow(
                            label: 'Surinkti artefaktai (Relics)',
                            value: '${state.relics.length} / 4',
                            valueColor: AppColors.gold,
                          ),
                          const SizedBox(height: 6),
                          _StatRow(
                            label: 'Margin Call skaičius',
                            value: '${state.marginCallsTotal}',
                            valueColor: state.marginCallsTotal > 0
                                ? AppColors.crimson
                                : AppColors.textPrimary,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: FilledButton.icon(
                        onPressed: onRestart,
                        style: FilledButton.styleFrom(
                          backgroundColor: accent,
                          foregroundColor: isWin
                              ? const Color(0xFF1A1202)
                              : Colors.white,
                        ),
                        icon: const Icon(Icons.replay_rounded),
                        label: const Text(
                          'Žaisti iš naujo',
                          style: TextStyle(
                            fontSize: 15,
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
        ),
      ),
    );
  }
}

class _StatRow extends StatelessWidget {
  const _StatRow({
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
            fontSize: 13.5,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

/// Procedurally drawn minimalist geometric Black Swan emblem.
class _BlackSwanEmblemPainter extends CustomPainter {
  const _BlackSwanEmblemPainter({required this.accentColor});

  final Color accentColor;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;

    canvas.drawCircle(
      Offset(cx, cy),
      size.width * 0.44,
      Paint()
        ..color = accentColor.withValues(alpha: 0.16)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
    );
    canvas.drawCircle(
      Offset(cx, cy),
      size.width * 0.44,
      Paint()
        ..color = accentColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );

    // Geometric origami swan silhouette
    final swan = Path()
      ..moveTo(size.width * 0.24, size.height * 0.64)
      ..lineTo(size.width * 0.48, size.height * 0.46)
      ..lineTo(size.width * 0.56, size.height * 0.24)
      ..lineTo(size.width * 0.68, size.height * 0.28)
      ..lineTo(size.width * 0.58, size.height * 0.36)
      ..lineTo(size.width * 0.76, size.height * 0.64)
      ..lineTo(size.width * 0.52, size.height * 0.72)
      ..close();

    canvas.drawPath(swan, Paint()..color = const Color(0xFF0A0E1A));
    canvas.drawPath(
      swan,
      Paint()
        ..color = accentColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _BlackSwanEmblemPainter oldDelegate) =>
      oldDelegate.accentColor != accentColor;
}
