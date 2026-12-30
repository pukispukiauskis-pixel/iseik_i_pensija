import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../app_theme.dart';

/// Procedurally painted glowing neon die (1..6) with animated roll spin/bounce.
class NeonDice extends StatelessWidget {
  const NeonDice({
    super.key,
    required this.value,
    required this.accentColor,
    this.size = 56,
    this.isRolling = false,
    this.spinTurns = 0.0,
  });

  /// Face value 1..6 (values <= 0 display 1 as idle face).
  final int value;
  final Color accentColor;
  final double size;
  final bool isRolling;

  /// Cumulative rotation turns updated while rolling so the die visibly spins.
  final double spinTurns;

  @override
  Widget build(BuildContext context) {
    final displayValue = value.clamp(1, 6);

    return AnimatedScale(
      scale: isRolling ? 1.15 : 1.0,
      duration: const Duration(milliseconds: 110),
      curve: Curves.easeOutBack,
      child: AnimatedRotation(
        turns: spinTurns,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeInOut,
        child: SizedBox(
          width: size,
          height: size,
          child: CustomPaint(
            painter: _NeonDicePainter(
              value: displayValue,
              accentColor: accentColor,
              glowIntensity: isRolling ? 1.0 : 0.55,
            ),
          ),
        ),
      ),
    );
  }
}

class _NeonDicePainter extends CustomPainter {
  const _NeonDicePainter({
    required this.value,
    required this.accentColor,
    required this.glowIntensity,
  });

  final int value;
  final Color accentColor;
  final double glowIntensity;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(2, 2, size.width - 4, size.height - 4);
    final rrect = RRect.fromRectAndRadius(
      rect,
      Radius.circular(size.width * 0.22),
    );

    // Outer neon glow
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = accentColor.withValues(alpha: 0.45 * glowIntensity)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
    );

    // Dark cyber body
    canvas.drawRRect(
      rrect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF1D283E),
            Color(0xFF0C1220),
          ],
        ).createShader(rect),
    );

    // Neon rim border
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = accentColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.3,
    );

    // Standard die pip normalized coordinates
    const tl = Offset(0.27, 0.27);
    const tr = Offset(0.73, 0.27);
    const ml = Offset(0.27, 0.50);
    const mc = Offset(0.50, 0.50);
    const mr = Offset(0.73, 0.50);
    const bl = Offset(0.27, 0.73);
    const br = Offset(0.73, 0.73);

    final pips = switch (value) {
      1 => [mc],
      2 => [tl, br],
      3 => [tl, mc, br],
      4 => [tl, tr, bl, br],
      5 => [tl, tr, mc, bl, br],
      _ => [tl, tr, ml, mr, bl, br],
    };

    final pipRadius = max(3.0, size.width * 0.085);
    final pipGlow = Paint()
      ..color = accentColor.withValues(alpha: 0.65)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    final pipFill = Paint()..color = AppColors.textPrimary;

    for (final p in pips) {
      final center = Offset(p.dx * size.width, p.dy * size.height);
      canvas.drawCircle(center, pipRadius * 1.4, pipGlow);
      canvas.drawCircle(center, pipRadius, pipFill);
    }
  }

  @override
  bool shouldRepaint(covariant _NeonDicePainter oldDelegate) =>
      oldDelegate.value != value ||
      oldDelegate.accentColor != accentColor ||
      oldDelegate.glowIntensity != glowIntensity;
}
