import 'package:material_ui/material_ui.dart';

import '../app_theme.dart';

/// Procedural neon Risk Thermometer (0–100%) that turns crimson and pulses above 75%.
class RiskThermometer extends StatefulWidget {
  const RiskThermometer({
    super.key,
    required this.risk,
    this.previewRisk,
    this.marginCallPreview = false,
    this.parachuteReady = false,
  });

  final int risk;
  final int? previewRisk;
  final bool marginCallPreview;
  final bool parachuteReady;

  @override
  State<RiskThermometer> createState() => _RiskThermometerState();
}

class _RiskThermometerState extends State<RiskThermometer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final displayRisk = widget.risk.clamp(0, 100);
    final isDanger = displayRisk >= 75 || widget.marginCallPreview;
    final barColor = isDanger
        ? AppColors.crimson
        : (displayRisk >= 45 ? AppColors.gold : AppColors.cyan);

    return AnimatedBuilder(
      animation: _pulseController,
      builder: (context, _) {
        final pulse = isDanger ? _pulseController.value : 0.0;
        final previewDelta = widget.previewRisk != null
            ? widget.previewRisk! - displayRisk
            : 0;

        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: isDanger
                ? AppColors.crimson.withValues(alpha: 0.12 + 0.12 * pulse)
                : AppColors.surfaceElevated,
            borderRadius: BorderRadius.circular(11),
            border: Border.all(
              color: isDanger
                  ? AppColors.crimson.withValues(alpha: 0.65 + 0.35 * pulse)
                  : AppColors.border,
              width: isDanger ? 1.6 : 1.0,
            ),
            boxShadow: isDanger
                ? [
                    BoxShadow(
                      color: AppColors.crimson
                          .withValues(alpha: 0.25 + 0.25 * pulse),
                      blurRadius: 14,
                    ),
                  ]
                : null,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Icon(
                    isDanger
                        ? Icons.local_fire_department_rounded
                        : Icons.thermostat_rounded,
                    size: 15,
                    color: barColor,
                  ),
                  const SizedBox(width: 4),
                  const Expanded(
                    child: Text(
                      'RIZIKA (MARGIN CALL 100%)',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.4,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    widget.marginCallPreview
                        ? '$displayRisk% → ⚠ 100%+'
                        : (previewDelta != 0
                            ? '$displayRisk% → ${widget.previewRisk}%'
                            : '$displayRisk%'),
                    style: TextStyle(
                      color: widget.marginCallPreview
                          ? AppColors.crimson
                          : barColor,
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              SizedBox(
                height: 10,
                child: CustomPaint(
                  painter: _RiskGaugePainter(
                    risk: displayRisk,
                    previewRisk: widget.previewRisk,
                    barColor: barColor,
                    parachuteReady: widget.parachuteReady,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _RiskGaugePainter extends CustomPainter {
  const _RiskGaugePainter({
    required this.risk,
    required this.previewRisk,
    required this.barColor,
    required this.parachuteReady,
  });

  final int risk;
  final int? previewRisk;
  final Color barColor;
  final bool parachuteReady;

  @override
  void paint(Canvas canvas, Size size) {
    final track = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(5),
    );
    canvas.drawRRect(track, Paint()..color = const Color(0xFF070B15));

    // Preview shadow fill when selecting cards
    if (previewRisk != null && previewRisk! > risk) {
      final prevFrac = (previewRisk! / 100.0).clamp(0.0, 1.0);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(0, 0, size.width * prevFrac, size.height),
          const Radius.circular(5),
        ),
        Paint()..color = AppColors.crimson.withValues(alpha: 0.38),
      );
    }

    // Active risk fill
    final fillFrac = (risk / 100.0).clamp(0.0, 1.0);
    if (fillFrac > 0) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(0, 0, size.width * fillFrac, size.height),
          const Radius.circular(5),
        ),
        Paint()..color = barColor,
      );
    }

    // 75% danger threshold marker
    final dangerX = size.width * 0.75;
    canvas.drawLine(
      Offset(dangerX, 0),
      Offset(dangerX, size.height),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.45)
        ..strokeWidth = 1.4,
    );

    // 95% Golden Parachute safety line
    if (parachuteReady) {
      final shieldX = size.width * 0.95;
      canvas.drawLine(
        Offset(shieldX, 0),
        Offset(shieldX, size.height),
        Paint()
          ..color = AppColors.gold
          ..strokeWidth = 2.0,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RiskGaugePainter oldDelegate) =>
      oldDelegate.risk != risk ||
      oldDelegate.previewRisk != previewRisk ||
      oldDelegate.barColor != barColor ||
      oldDelegate.parachuteReady != parachuteReady;
}
