import 'package:material_ui/material_ui.dart';

import '../../models/futures_position.dart';
import '../app_theme.dart';
import '../formatters.dart';

/// Card displaying an active isolated-margin futures position with live PnL, ROI%, and liquidation price.
class FuturesPositionCard extends StatelessWidget {
  const FuturesPositionCard({
    super.key,
    required this.position,
    required this.currentPrice,
    required this.canClose,
    required this.onClosePosition,
  });

  final FuturesPosition position;
  final double currentPrice;
  final bool canClose;
  final VoidCallback onClosePosition;

  @override
  Widget build(BuildContext context) {
    final isLong = position.side == PositionSide.long;
    final sideColor = isLong ? AppColors.profit : AppColors.loss;
    final pnl = position.unrealizedPnl(currentPrice);
    final roi = position.roiPercent(currentPrice);
    final pnlColor = pnl >= 0 ? AppColors.profit : AppColors.loss;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: sideColor.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: sideColor.withValues(alpha: 0.6)),
                  ),
                  child: Text(
                    '${position.side.displayNameLt} ${position.leverage}x',
                    style: TextStyle(
                      color: sideColor,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    position.assetName,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                OutlinedButton(
                  onPressed: canClose ? onClosePosition : null,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.textPrimary,
                    side: const BorderSide(color: AppColors.border),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  ),
                  child: const Text('Uždaryti'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _MetricTile(
                    label: 'PnL (nerealiz.)',
                    value: Formatters.eur(pnl, showSign: true),
                    valueColor: pnlColor,
                  ),
                ),
                Expanded(
                  child: _MetricTile(
                    label: 'ROI %',
                    value: Formatters.percent(roi),
                    valueColor: pnlColor,
                  ),
                ),
                Expanded(
                  child: _MetricTile(
                    label: 'Likvidacijos kaina',
                    value: Formatters.eur(position.liquidationPrice),
                    valueColor: AppColors.warning,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            const Divider(height: 1),
            const SizedBox(height: 8),
            Wrap(
              spacing: 14,
              runSpacing: 4,
              children: [
                Text(
                  'Įėjimo kaina: ${Formatters.eur(position.entryPrice)}',
                  style: const TextStyle(
                      color: AppColors.textSecondary, fontSize: 12),
                ),
                Text(
                  'Dabartinė: ${Formatters.eur(currentPrice)}',
                  style: const TextStyle(
                      color: AppColors.textSecondary, fontSize: 12),
                ),
                Text(
                  'Marža: ${Formatters.eur(position.margin)} / ${Formatters.eur(position.initialMargin)}',
                  style: const TextStyle(
                      color: AppColors.textSecondary, fontSize: 12),
                ),
                Text(
                  'Funding sumokėta: ${Formatters.eur(position.totalFundingPaid)}',
                  style: const TextStyle(
                      color: AppColors.textSecondary, fontSize: 12),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.label,
    required this.value,
    required this.valueColor,
  });

  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: AppColors.textSecondary,
            fontSize: 11,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            color: valueColor,
            fontSize: 14,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}
