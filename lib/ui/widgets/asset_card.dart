import 'package:material_ui/material_ui.dart';

import '../../models/asset.dart';
import '../../models/player_state.dart';
import '../app_theme.dart';
import '../formatters.dart';

/// Card displaying a single asset's market metrics, spot holdings, chart trigger, and trade actions.
class AssetCard extends StatelessWidget {
  const AssetCard({
    super.key,
    required this.asset,
    required this.holding,
    required this.canTrade,
    required this.onShowChart,
    required this.onBuySpot,
    required this.onSellSpot,
    required this.onOpenFutures,
  });

  final Asset asset;
  final SpotHolding? holding;
  final bool canTrade;
  final VoidCallback onShowChart;
  final VoidCallback onBuySpot;
  final VoidCallback onSellSpot;
  final VoidCallback onOpenFutures;

  @override
  Widget build(BuildContext context) {
    final pctChange = asset.priceChangePercent;
    final changeColor = pctChange > 0
        ? AppColors.profit
        : (pctChange < 0 ? AppColors.loss : AppColors.textSecondary);

    final ownedQty = holding?.quantity ?? 0.0;
    final ownedValue = ownedQty * asset.price;
    final passivePerQuarter = ownedValue * asset.quarterlyYield;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onShowChart,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                asset.name,
                                style: const TextStyle(
                                  color: AppColors.textPrimary,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceElevated,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: Text(
                                asset.ticker,
                                style: const TextStyle(
                                  color: AppColors.accent,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            const Icon(
                              Icons.show_chart_rounded,
                              size: 16,
                              color: AppColors.textSecondary,
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${asset.yieldLabel}: ${(asset.quarterlyYield * 100).toStringAsFixed(1)}% / ketv.  •  Beta: ${asset.beta.toStringAsFixed(1)}  •  Vol: ${(asset.volatility * 100).toStringAsFixed(0)}%',
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        Formatters.eur(asset.price),
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        Formatters.percent(pctChange),
                        style: TextStyle(
                          color: changeColor,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'Ketvirčio rėžis: ${Formatters.eur(asset.quarterLow)} – ${Formatters.eur(asset.quarterHigh)}',
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 11,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'Grafikas ↗',
                    style: TextStyle(
                      color: AppColors.accent,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.surfaceElevated,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Wrap(
                  spacing: 14,
                  runSpacing: 4,
                  children: [
                    Text(
                      'Turima: ${Formatters.quantity(ownedQty)} vnt.',
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      'Vertė: ${Formatters.eur(ownedValue)}',
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                    Text(
                      'Pasyvios pajamos: +${Formatters.eur(passivePerQuarter)} / ketv.',
                      style: TextStyle(
                        color: passivePerQuarter > 0
                            ? AppColors.profit
                            : AppColors.textSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.tonal(
                      onPressed: canTrade ? onBuySpot : null,
                      style: FilledButton.styleFrom(
                        backgroundColor:
                            AppColors.profit.withValues(alpha: 0.16),
                        foregroundColor: AppColors.profit,
                        padding: const EdgeInsets.symmetric(vertical: 10),
                      ),
                      child: const Text('Pirkti',
                          style: TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.tonal(
                      onPressed: (canTrade && ownedQty > 0) ? onSellSpot : null,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.loss.withValues(alpha: 0.16),
                        foregroundColor: AppColors.loss,
                        padding: const EdgeInsets.symmetric(vertical: 10),
                      ),
                      child: const Text('Parduoti',
                          style: TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.tonal(
                      onPressed: canTrade ? onOpenFutures : null,
                      style: FilledButton.styleFrom(
                        backgroundColor:
                            AppColors.purple.withValues(alpha: 0.18),
                        foregroundColor: AppColors.purple,
                        padding: const EdgeInsets.symmetric(vertical: 10),
                      ),
                      child: const Text('Futures',
                          style: TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
