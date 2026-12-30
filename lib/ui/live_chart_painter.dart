import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../models/trade_position.dart';
import 'app_theme.dart';
import 'formatters.dart';

/// High-FPS procedural CustomPainter rendering the scrolling neon price line,
/// subtle EMA(20) trend line underneath, directional gradient fill, Entry line, and LIQ line.
class LiveChartPainter extends CustomPainter {
  const LiveChartPainter({
    required this.prices,
    required this.emaPrices,
    required this.currentPrice,
    this.openPosition,
  });

  final List<double> prices;
  final List<double> emaPrices;
  final double currentPrice;
  final TradePosition? openPosition;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0 || prices.isEmpty) return;

    const topPad = 24.0;
    const bottomPad = 20.0;
    const leftPad = 6.0;
    const rightPad = 76.0;
    final chartWidth = max(10.0, size.width - leftPad - rightPad);
    final chartHeight = max(10.0, size.height - topPad - bottomPad);

    // Determine dynamic Y-axis bounds including EMA, Entry, and nearby LIQ line.
    var minP = prices.reduce(min);
    var maxP = prices.reduce(max);
    if (emaPrices.isNotEmpty) {
      minP = min(minP, emaPrices.reduce(min));
      maxP = max(maxP, emaPrices.reduce(max));
    }
    if (openPosition != null) {
      minP = min(minP, openPosition!.entryPrice);
      maxP = max(maxP, openPosition!.entryPrice);
      final liq = openPosition!.liquidationPrice;
      if ((liq - currentPrice).abs() / max(1.0, currentPrice) <= 0.08) {
        minP = min(minP, liq);
        maxP = max(maxP, liq);
      }
    }

    final span = max(maxP - minP, currentPrice * 0.004);
    final yMin = minP - span * 0.16;
    final yMax = maxP + span * 0.16;

    double priceToY(double price) {
      final t = ((price - yMin) / max(1e-6, yMax - yMin)).clamp(0.0, 1.0);
      return topPad + chartHeight * (1.0 - t);
    }

    // 1. Subtle cyber grid + right-hand USD axis labels
    final gridPaint = Paint()
      ..color = AppColors.border.withValues(alpha: 0.45)
      ..strokeWidth = 1.0;

    const gridRows = 4;
    for (var i = 0; i <= gridRows; i++) {
      final frac = i / gridRows;
      final y = topPad + chartHeight * frac;
      canvas.drawLine(
        Offset(leftPad, y),
        Offset(leftPad + chartWidth, y),
        gridPaint,
      );

      final labelPrice = yMax - (yMax - yMin) * frac;
      _drawLabel(
        canvas,
        text: '${labelPrice.toStringAsFixed(0)} \$',
        offset: Offset(leftPad + chartWidth + 6, y - 6),
        color: AppColors.textSecondary.withValues(alpha: 0.75),
        fontSize: 10,
      );
    }

    final stepX =
        prices.length > 1 ? chartWidth / (prices.length - 1) : chartWidth;

    // 2. Subtle semi-transparent gold/cyan EMA(20) trend line underneath main price curve
    if (emaPrices.length >= 2) {
      final emaPath = Path();
      final count = min(emaPrices.length, prices.length);
      for (var i = 0; i < count; i++) {
        final x = leftPad + i * stepX;
        final y = priceToY(emaPrices[i]);
        if (i == 0) {
          emaPath.moveTo(x, y);
        } else {
          emaPath.lineTo(x, y);
        }
      }
      canvas.drawPath(
        emaPath,
        Paint()
          ..color = AppColors.gold.withValues(alpha: 0.50)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.9
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round,
      );
    }

    // 3. Determine line color: green when above recent anchor / rising, crimson when falling
    final anchorIdx = max(0, prices.length - 10);
    final isRising = currentPrice >= prices[anchorIdx];
    final lineColor = isRising ? AppColors.profit : AppColors.loss;

    // 4. Build glowing price curve and gradient area fill
    final path = Path();
    final fillPath = Path();

    for (var i = 0; i < prices.length; i++) {
      final x = leftPad + i * stepX;
      final y = priceToY(prices[i]);
      if (i == 0) {
        path.moveTo(x, y);
        fillPath.moveTo(x, topPad + chartHeight);
        fillPath.lineTo(x, y);
      } else {
        path.lineTo(x, y);
        fillPath.lineTo(x, y);
      }
    }

    final lastX = leftPad + (prices.length - 1) * stepX;
    final lastY = priceToY(prices.last);
    fillPath.lineTo(lastX, topPad + chartHeight);
    fillPath.close();

    // Gradient area fill under the line
    canvas.drawPath(
      fillPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            lineColor.withValues(alpha: 0.28),
            lineColor.withValues(alpha: 0.01),
          ],
        ).createShader(
          Rect.fromLTWH(leftPad, topPad, chartWidth, chartHeight),
        ),
    );

    // Outer neon bloom on price line
    canvas.drawPath(
      path,
      Paint()
        ..color = lineColor.withValues(alpha: 0.40)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6.0
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );

    // Crisp bright neon price line
    canvas.drawPath(
      path,
      Paint()
        ..color = lineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );

    // 5. Open position ENTRY and LIQUIDATION dashed lines
    if (openPosition != null) {
      final entryY = priceToY(openPosition!.entryPrice);
      _drawDashedLine(
        canvas,
        start: Offset(leftPad, entryY),
        end: Offset(leftPad + chartWidth, entryY),
        color: AppColors.cyan,
        strokeWidth: 1.5,
      );
      _drawPillTag(
        canvas,
        text: 'ENTRY ${openPosition!.entryPrice.toStringAsFixed(0)}',
        y: entryY,
        rightEdge: leftPad + chartWidth,
        bgColor: AppColors.cyan,
        textColor: const Color(0xFF04101A),
      );

      final liqPrice = openPosition!.liquidationPrice;
      final liqY = priceToY(liqPrice).clamp(topPad, topPad + chartHeight);
      _drawDashedLine(
        canvas,
        start: Offset(leftPad, liqY),
        end: Offset(leftPad + chartWidth, liqY),
        color: AppColors.loss,
        strokeWidth: 1.8,
      );
      _drawPillTag(
        canvas,
        text: 'LIQ ${liqPrice.toStringAsFixed(0)}',
        y: liqY,
        rightEdge: leftPad + chartWidth,
        bgColor: AppColors.loss,
        textColor: Colors.white,
      );
    }

    // 6. Glowing live price head dot + right-side price badge
    canvas.drawCircle(
      Offset(lastX, lastY),
      9.0,
      Paint()
        ..color = lineColor.withValues(alpha: 0.40)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    canvas.drawCircle(
      Offset(lastX, lastY),
      4.5,
      Paint()..color = Colors.white,
    );
    canvas.drawCircle(
      Offset(lastX, lastY),
      4.5,
      Paint()
        ..color = lineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );

    _drawPillTag(
      canvas,
      text: Formatters.usdPrice(currentPrice),
      y: lastY,
      rightEdge: size.width - 4,
      bgColor: lineColor,
      textColor: const Color(0xFF04101A),
      alignRight: true,
    );
  }

  void _drawDashedLine(
    Canvas canvas, {
    required Offset start,
    required Offset end,
    required Color color,
    required double strokeWidth,
  }) {
    final paint = Paint()
      ..color = color.withValues(alpha: 0.85)
      ..strokeWidth = strokeWidth;
    const dashLen = 7.0;
    const gapLen = 5.0;
    var x = start.dx;
    while (x < end.dx) {
      final nextX = min(x + dashLen, end.dx);
      canvas.drawLine(Offset(x, start.dy), Offset(nextX, end.dy), paint);
      x += dashLen + gapLen;
    }
  }

  void _drawPillTag(
    Canvas canvas, {
    required String text,
    required double y,
    required double rightEdge,
    required Color bgColor,
    required Color textColor,
    bool alignRight = false,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: textColor,
          fontSize: 9.5,
          fontWeight: FontWeight.w900,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    final pillW = tp.width + 10;
    final pillH = tp.height + 4;
    final left = alignRight ? (rightEdge - pillW) : 10.0;
    final top = y - pillH / 2;

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(left, top, pillW, pillH),
        const Radius.circular(5),
      ),
      Paint()..color = bgColor,
    );
    tp.paint(canvas, Offset(left + 5, top + 2));
  }

  void _drawLabel(
    Canvas canvas, {
    required String text,
    required Offset offset,
    required Color color,
    required double fontSize,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: fontSize,
          fontWeight: FontWeight.w600,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, offset);
  }

  @override
  bool shouldRepaint(covariant LiveChartPainter oldDelegate) =>
      oldDelegate.currentPrice != currentPrice ||
      oldDelegate.prices.length != prices.length ||
      oldDelegate.emaPrices.length != emaPrices.length ||
      oldDelegate.openPosition != openPosition;
}
