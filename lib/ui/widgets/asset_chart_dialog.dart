import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/asset.dart';
import '../app_theme.dart';
import '../formatters.dart';

/// Opens a Dark Mode modal displaying the historical closing price LineChart for [asset].
Future<void> showAssetChartDialog({
  required BuildContext context,
  required Asset asset,
}) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => AssetChartDialog(asset: asset),
  );
}

/// Interactive Dark Mode price history chart dialog built with `fl_chart`.
class AssetChartDialog extends StatelessWidget {
  const AssetChartDialog({
    super.key,
    required this.asset,
  });

  final Asset asset;

  @override
  Widget build(BuildContext context) {
    final history = asset.effectivePriceHistory;
    final startPrice = history.first;
    final currentPrice = history.last;
    final isPositive = currentPrice >= startPrice;
    final lineColor = isPositive ? AppColors.profit : AppColors.loss;
    final totalChangePct = asset.totalReturnPercent;

    final minPrice = history.reduce(min);
    final maxPrice = history.reduce(max);
    final spread = maxPrice - minPrice;
    final padding = spread > 0 ? spread * 0.15 : max(1.0, currentPrice * 0.10);
    final minY = max(0.0, minPrice - padding);
    final maxY = maxPrice + padding;

    final spots = <FlSpot>[
      for (var i = 0; i < history.length; i++) FlSpot(i.toDouble(), history[i]),
    ];

    final maxX = history.length > 1 ? (history.length - 1).toDouble() : 1.0;

    return AlertDialog(
      backgroundColor: AppColors.surface,
      titlePadding: const EdgeInsets.fromLTRB(20, 18, 12, 8),
      title: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${asset.name} (${asset.ticker})',
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Kainos istorija (${history.length == 1 ? "pradinis taškas" : "${history.length - 1} praėję ketv."})',
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close_rounded, color: AppColors.textSecondary),
          ),
        ],
      ),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 12,
                runSpacing: 8,
                children: [
                  _ChartStatChip(
                    label: 'Startinė',
                    value: Formatters.eur(startPrice),
                    color: AppColors.textSecondary,
                  ),
                  _ChartStatChip(
                    label: 'Dabartinė',
                    value: Formatters.eur(currentPrice),
                    color: AppColors.textPrimary,
                  ),
                  _ChartStatChip(
                    label: 'Pokytis nuo starto',
                    value: Formatters.percent(totalChangePct),
                    color: lineColor,
                  ),
                  _ChartStatChip(
                    label: 'Min / Max',
                    value:
                        '${Formatters.eur(minPrice, decimals: 0)} – ${Formatters.eur(maxPrice, decimals: 0)}',
                    color: AppColors.accent,
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Container(
                height: 240,
                padding: const EdgeInsets.fromLTRB(8, 16, 16, 8),
                decoration: BoxDecoration(
                  color: AppColors.surfaceElevated,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: LineChart(
                  LineChartData(
                    minX: 0,
                    maxX: maxX,
                    minY: minY,
                    maxY: maxY,
                    gridData: FlGridData(
                      show: true,
                      drawVerticalLine: false,
                      getDrawingHorizontalLine: (_) => const FlLine(
                        color: AppColors.border,
                        strokeWidth: 1,
                        dashArray: [4, 4],
                      ),
                    ),
                    borderData: FlBorderData(show: false),
                    titlesData: FlTitlesData(
                      topTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      rightTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      leftTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 60,
                          getTitlesWidget: (value, meta) {
                            if (value == meta.min || value == meta.max) {
                              return const SizedBox.shrink();
                            }
                            return Text(
                              _compactEur(value),
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 10,
                              ),
                            );
                          },
                        ),
                      ),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 24,
                          interval: max(1.0, (maxX / 5).ceilToDouble()),
                          getTitlesWidget: (value, meta) {
                            final idx = value.round();
                            if (idx < 0 || idx >= history.length) {
                              return const SizedBox.shrink();
                            }
                            return Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(
                                idx == 0 ? 'Start' : 'K$idx',
                                style: const TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 10,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    extraLinesData: ExtraLinesData(
                      horizontalLines: [
                        HorizontalLine(
                          y: startPrice,
                          color: AppColors.textSecondary.withValues(alpha: 0.45),
                          strokeWidth: 1,
                          dashArray: [5, 5],
                        ),
                      ],
                    ),
                    lineTouchData: LineTouchData(
                      touchTooltipData: LineTouchTooltipData(
                        getTooltipColor: (_) => AppColors.surface,
                        getTooltipItems: (touchedSpots) {
                          return touchedSpots.map((spot) {
                            final qIdx = spot.x.round();
                            final qLabel =
                                qIdx == 0 ? 'Pradinė' : 'Ketvirtis $qIdx';
                            return LineTooltipItem(
                              '$qLabel\n${Formatters.eur(spot.y)}',
                              TextStyle(
                                color: lineColor,
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                              ),
                            );
                          }).toList();
                        },
                      ),
                    ),
                    lineBarsData: [
                      LineChartBarData(
                        spots: spots,
                        isCurved: history.length > 2,
                        curveSmoothness: 0.25,
                        color: lineColor,
                        barWidth: 3,
                        isStrokeCapRound: true,
                        dotData: FlDotData(
                          show: history.length <= 12,
                          getDotPainter: (spot, pct, bar, idx) =>
                              FlDotCirclePainter(
                            radius: idx == history.length - 1 ? 4.5 : 2.8,
                            color: lineColor,
                            strokeWidth: 1.5,
                            strokeColor: AppColors.surface,
                          ),
                        ),
                        belowBarData: BarAreaData(
                          show: true,
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              lineColor.withValues(alpha: 0.28),
                              lineColor.withValues(alpha: 0.02),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (history.length == 1) ...[
                const SizedBox(height: 10),
                const Text(
                  'Paspauskite „Kitas ketvirtis“, kad pradėtumėte kaupti kainos istoriją grafike.',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Uždaryti'),
        ),
      ],
    );
  }

  String _compactEur(double value) {
    if (value >= 10000) {
      return '${(value / 1000).toStringAsFixed(0)}k €';
    }
    if (value >= 1000) {
      return '${(value / 1000).toStringAsFixed(1)}k €';
    }
    return '${value.toStringAsFixed(0)} €';
  }
}

class _ChartStatChip extends StatelessWidget {
  const _ChartStatChip({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: const TextStyle(color: AppColors.textSecondary, fontSize: 10),
          ),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
