import 'package:material_ui/material_ui.dart';

import '../../models/game_card.dart';
import '../app_theme.dart';
import '../formatters.dart';

/// Procedurally styled interactive neon playing card that lifts and glows when selected.
class PlayingCardWidget extends StatelessWidget {
  const PlayingCardWidget({
    super.key,
    required this.card,
    required this.isSelected,
    required this.onTap,
    this.selectionOrder,
    this.isCompact = false,
  });

  final GameCard card;
  final bool isSelected;
  final VoidCallback? onTap;

  /// Optional 1..3 combo sequence badge shown when selected.
  final int? selectionOrder;
  final bool isCompact;

  @override
  Widget build(BuildContext context) {
    final accent = Color(card.accentColorHex);
    final riskColor = card.riskDelta > 0
        ? AppColors.crimson
        : (card.riskDelta < 0 ? AppColors.emerald : AppColors.textSecondary);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 170),
      curve: Curves.easeOutCubic,
      transform: Matrix4.translationValues(0, isSelected ? -14.0 : 0.0, 0),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: CustomPaint(
            painter: _CyberCardFramePainter(
              accentColor: accent,
              isSelected: isSelected,
              isUpgraded: card.isUpgraded,
            ),
            child: Container(
              padding: EdgeInsets.all(isCompact ? 6 : 10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                boxShadow: isSelected
                    ? [
                        BoxShadow(
                          color: accent.withValues(alpha: 0.45),
                          blurRadius: 16,
                          spreadRadius: 1,
                        ),
                      ]
                    : null,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Top row: category icon + selection order or upgraded star
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Icon(
                        _categoryIcon(card.category),
                        size: isCompact ? 15 : 18,
                        color: accent,
                      ),
                      if (selectionOrder != null)
                        Container(
                          width: isCompact ? 18 : 22,
                          height: isCompact ? 18 : 22,
                          decoration: BoxDecoration(
                            color: accent,
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            '$selectionOrder',
                            style: TextStyle(
                              color: const Color(0xFF04101A),
                              fontSize: isCompact ? 10 : 11,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        )
                      else if (card.isUpgraded)
                        Icon(
                          Icons.auto_awesome_rounded,
                          size: isCompact ? 13 : 16,
                          color: AppColors.gold,
                        ),
                    ],
                  ),

                  // Card Name
                  Text(
                    card.name,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: isCompact ? 10 : 12.5,
                      fontWeight: FontWeight.w800,
                      height: 1.15,
                    ),
                  ),

                  // Primary numerical value badge (Base € or Mult x or Short)
                  Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: isCompact ? 4 : 6,
                      vertical: isCompact ? 3 : 5,
                    ),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: accent.withValues(alpha: 0.55),
                      ),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        _primaryEffectLabel(card),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: accent,
                          fontSize: isCompact ? 11 : 13.5,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),

                  // Risk pill
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: riskColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        _riskLabel(card.riskDelta),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: riskColor,
                          fontSize: isCompact ? 9 : 10.5,
                          fontWeight: FontWeight.w800,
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
    );
  }

  String _primaryEffectLabel(GameCard card) {
    if (card.profitPerCurrentRisk > 0) {
      return '+${card.profitPerCurrentRisk.toInt()} € / 1% riz.';
    }
    if (card.multMultiplier != 1.0 && card.baseProfit > 0) {
      return '${Formatters.eur(card.baseProfit, showSign: true)} • ${Formatters.mult(card.multMultiplier)}';
    }
    if (card.multMultiplier != 1.0) {
      return '${Formatters.mult(card.multMultiplier)} MULT';
    }
    return Formatters.eur(card.baseProfit, showSign: true);
  }

  String _riskLabel(int delta) {
    if (delta > 0) return '+$delta% RIZIKOS';
    if (delta < 0) return '$delta% RIZIKOS';
    return '0% RIZIKOS';
  }

  IconData _categoryIcon(CardCategory category) {
    switch (category) {
      case CardCategory.income:
        return Icons.payments_rounded;
      case CardCategory.leverage:
        return Icons.bolt_rounded;
      case CardCategory.hedge:
        return Icons.shield_rounded;
      case CardCategory.special:
        return Icons.diamond_rounded;
    }
  }
}

class _CyberCardFramePainter extends CustomPainter {
  const _CyberCardFramePainter({
    required this.accentColor,
    required this.isSelected,
    required this.isUpgraded,
  });

  final Color accentColor;
  final bool isSelected;
  final bool isUpgraded;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(14));

    // Deep OLED card gradient
    canvas.drawRRect(
      rrect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            isSelected
                ? Color.lerp(const Color(0xFF141E33), accentColor, 0.22)!
                : const Color(0xFF111829),
            const Color(0xFF070B16),
          ],
        ).createShader(rect),
    );

    // Subtle diagonal cyber sheen for upgraded cards
    if (isUpgraded) {
      canvas.drawLine(
        Offset(size.width * 0.15, 0),
        Offset(size.width, size.height * 0.55),
        Paint()
          ..color = AppColors.gold.withValues(alpha: 0.12)
          ..strokeWidth = 10,
      );
    }

    // Outer neon border
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = isSelected
            ? accentColor
            : accentColor.withValues(alpha: 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = isSelected ? 2.4 : 1.2,
    );

    // Top-right cyber corner accent tick
    canvas.drawLine(
      Offset(size.width - 14, 3),
      Offset(size.width - 4, 3),
      Paint()
        ..color = accentColor.withValues(alpha: 0.85)
        ..strokeWidth = 2.0,
    );
  }

  @override
  bool shouldRepaint(covariant _CyberCardFramePainter oldDelegate) =>
      oldDelegate.accentColor != accentColor ||
      oldDelegate.isSelected != isSelected ||
      oldDelegate.isUpgraded != isUpgraded;
}
