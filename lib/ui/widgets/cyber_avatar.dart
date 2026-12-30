import 'package:material_ui/material_ui.dart';

import '../../models/player_profile.dart';

/// Procedurally painted glowing neon cyber avatar used in SetupScreen and on the 2D city map.
class CyberAvatar extends StatelessWidget {
  const CyberAvatar({
    super.key,
    required this.style,
    this.size = 44,
    this.label,
    this.pulse = 0.5,
  });

  final AvatarStyle style;
  final double size;
  final String? label;

  /// Animation value 0.0..1.0 used for subtle neon halo breathing.
  final double pulse;

  @override
  Widget build(BuildContext context) {
    final neonColor = Color(style.colorHex);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (label != null && label!.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(
              color: const Color(0xDD080D17),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: neonColor.withValues(alpha: 0.85)),
              boxShadow: [
                BoxShadow(
                  color: neonColor.withValues(alpha: 0.45),
                  blurRadius: 8,
                ),
              ],
            ),
            child: Text(
              label!,
              style: TextStyle(
                color: neonColor,
                fontSize: 10,
                fontWeight: FontWeight.w800,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(height: 3),
        ],
        SizedBox(
          width: size,
          height: size,
          child: CustomPaint(
            painter: _CyberAvatarPainter(
              neonColor: neonColor,
              pulse: pulse,
            ),
          ),
        ),
      ],
    );
  }
}

class _CyberAvatarPainter extends CustomPainter {
  const _CyberAvatarPainter({
    required this.neonColor,
    required this.pulse,
  });

  final Color neonColor;
  final double pulse;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final radius = size.width * 0.36;

    // Ground neon ring halo
    final haloPaint = Paint()
      ..color = neonColor.withValues(alpha: 0.22 + 0.16 * pulse)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
    canvas.drawCircle(Offset(cx, cy + radius * 0.45), radius * 0.95, haloPaint);

    // Outer neon aura
    final ringPaint = Paint()
      ..color = neonColor.withValues(alpha: 0.75)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8;
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, size.height * 0.84),
        width: size.width * 0.72,
        height: size.height * 0.22,
      ),
      ringPaint,
    );

    // Cyber jacket / torso
    final bodyRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(cx, cy + radius * 0.42),
        width: radius * 1.18,
        height: radius * 1.02,
      ),
      Radius.circular(radius * 0.4),
    );
    canvas.drawRRect(
      bodyRect,
      Paint()..color = const Color(0xFF101827),
    );
    canvas.drawRRect(
      bodyRect,
      Paint()
        ..color = neonColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );

    // Jacket center neon stripe
    canvas.drawLine(
      Offset(cx, cy + radius * 0.05),
      Offset(cx, cy + radius * 0.88),
      Paint()
        ..color = neonColor.withValues(alpha: 0.9)
        ..strokeWidth = 2.0,
    );

    // Head
    final headCenter = Offset(cx, cy - radius * 0.36);
    final headRadius = radius * 0.56;
    canvas.drawCircle(
      headCenter,
      headRadius,
      Paint()..color = const Color(0xFF1A2438),
    );
    canvas.drawCircle(
      headCenter,
      headRadius,
      Paint()
        ..color = neonColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );

    // Glowing cyber visor
    final visorRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(cx, headCenter.dy - headRadius * 0.05),
        width: headRadius * 1.38,
        height: headRadius * 0.48,
      ),
      const Radius.circular(4),
    );
    canvas.drawRRect(
      visorRect,
      Paint()..color = neonColor,
    );
  }

  @override
  bool shouldRepaint(covariant _CyberAvatarPainter oldDelegate) =>
      oldDelegate.neonColor != neonColor || oldDelegate.pulse != pulse;
}
