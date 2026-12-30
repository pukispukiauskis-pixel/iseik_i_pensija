import 'package:material_ui/material_ui.dart';

import '../../engine/game_controller.dart';
import '../../models/models.dart';
import '../app_theme.dart';
import '../formatters.dart';
import 'asset_card.dart';
import 'asset_chart_dialog.dart';
import 'bank_loans_card.dart';
import 'macro_news_banner.dart';
import 'trade_dialogs.dart';

/// Opens an interactive Dark Mode BottomSheet tailored to the landed [BoardTile].
Future<void> showBoardTileModal({
  required BuildContext context,
  required GameController controller,
  required BoardTile tile,
  required VoidCallback onOpenExchangeTab,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      side: BorderSide(color: AppColors.border),
    ),
    builder: (sheetContext) {
      return ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final canTrade = !controller.player.isGameOver &&
              !controller.player.hasPendingLifeEvent &&
              controller.player.actionPoints > 0;

          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 22),
              child: _TileModalBody(
                controller: controller,
                tile: tile,
                canTrade: canTrade,
                onOpenExchangeTab: () {
                  Navigator.of(sheetContext).pop();
                  onOpenExchangeTab();
                },
              ),
            ),
          );
        },
      );
    },
  );
}

class _TileModalBody extends StatelessWidget {
  const _TileModalBody({
    required this.controller,
    required this.tile,
    required this.canTrade,
    required this.onOpenExchangeTab,
  });

  final GameController controller;
  final BoardTile tile;
  final bool canTrade;
  final VoidCallback onOpenExchangeTab;

  @override
  Widget build(BuildContext context) {
    final accent = Color(tile.accentColorHex);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(Icons.hexagon_outlined, color: accent, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tile.title,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    'Grynieji: ${Formatters.eur(controller.player.cash)}  •  Veiksmai: ${controller.player.actionPoints}/${controller.player.maxActionPoints}',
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
              icon: const Icon(Icons.close_rounded,
                  color: AppColors.textSecondary),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          tile.description,
          style: const TextStyle(
            color: AppColors.textSecondary,
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 14),
        ..._buildTileSpecificWidgets(context),
      ],
    );
  }

  List<Widget> _buildTileSpecificWidgets(BuildContext context) {
    switch (tile.type) {
      case BoardTileType.cryptoExchange:
        final btc = controller.assetById('btc');
        return [
          if (btc != null)
            _quickAssetCard(context, btc),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: onOpenExchangeTab,
            icon: const Icon(Icons.candlestick_chart_rounded),
            label: const Text('Atidaryti visą Portfelį & Biržą'),
          ),
        ];

      case BoardTileType.stocksEtf:
        final spy = controller.assetById('sp500_etf');
        final bonds = controller.assetById('gov_bonds');
        return [
          if (spy != null) _quickAssetCard(context, spy),
          if (bonds != null) ...[
            const SizedBox(height: 10),
            _quickAssetCard(context, bonds),
          ],
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: onOpenExchangeTab,
            icon: const Icon(Icons.candlestick_chart_rounded),
            label: const Text('Atidaryti visą Portfelį & Biržą'),
          ),
        ];

      case BoardTileType.realEstateBusiness:
        final isCrisis = controller.marketPhase == MarketPhase.crisis;
        final reit = controller.assetById('reit_fund');
        return [
          if (isCrisis)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.loss.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.loss),
              ),
              child: const Text(
                'KRIZĖS AKCIJA: -20% nuolaida visiems nekilnojamojo turto ir verslo pastatams!',
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          for (final prop in controller.cityProperties) ...[
            _PropertyQuickTile(
              controller: controller,
              property: prop,
              canAct: canTrade,
            ),
            const SizedBox(height: 8),
          ],
          if (reit != null) ...[
            const Divider(height: 20),
            _quickAssetCard(context, reit),
          ],
        ];

      case BoardTileType.futuresLeverage:
        return [
          const Text(
            'Pasirinkite turtą svertinei Long / Short (2x–10x) pozicijai:',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final asset in controller.assets)
                FilledButton.tonal(
                  onPressed: canTrade
                      ? () => showOpenFuturesDialog(
                            context: context,
                            controller: controller,
                            asset: asset,
                          )
                      : null,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.purple.withValues(alpha: 0.18),
                    foregroundColor: AppColors.purple,
                  ),
                  child: Text('${asset.ticker} (${Formatters.eur(asset.price, decimals: 0)})'),
                ),
            ],
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: onOpenExchangeTab,
            icon: const Icon(Icons.candlestick_chart_rounded),
            label: Text(
              'Peržiūrėti aktyvias Futures pozicijas (${controller.player.futuresPositions.length})',
            ),
          ),
        ];

      case BoardTileType.bankLoans:
        return [
          BankLoansCard(controller: controller),
        ];

      case BoardTileType.marketNews:
        final macro = controller.player.currentMacroEvent;
        final phase = controller.marketPhase;
        final phaseColor = AppColors.phaseColor(phase);
        return [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: phaseColor.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: phaseColor),
            ),
            child: Text(
              'Dabartinė rinkos fazė: ${phase.displayNameLt}',
              style: TextStyle(
                color: phaseColor,
                fontWeight: FontWeight.w800,
                fontSize: 14,
              ),
            ),
          ),
          if (macro != null) ...[
            const SizedBox(height: 10),
            MacroNewsBanner(event: macro),
          ],
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: onOpenExchangeTab,
            icon: const Icon(Icons.show_chart_rounded),
            label: const Text('Peržiūrėti turto kainas ir grafikus'),
          ),
        ];

      case BoardTileType.startSalary:
      case BoardTileType.lifeEvent:
      case BoardTileType.restEnergy:
      case BoardTileType.taxesExpenses:
        return [
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Supratau'),
          ),
        ];
    }
  }

  Widget _quickAssetCard(BuildContext context, Asset asset) {
    return AssetCard(
      asset: asset,
      holding: controller.player.holdings[asset.id],
      canTrade: canTrade,
      onShowChart: () => showAssetChartDialog(context: context, asset: asset),
      onBuySpot: () => showSpotBuyDialog(
        context: context,
        controller: controller,
        asset: asset,
      ),
      onSellSpot: () => showSpotSellDialog(
        context: context,
        controller: controller,
        asset: asset,
      ),
      onOpenFutures: () => showOpenFuturesDialog(
        context: context,
        controller: controller,
        asset: asset,
      ),
    );
  }
}

class _PropertyQuickTile extends StatelessWidget {
  const _PropertyQuickTile({
    required this.controller,
    required this.property,
    required this.canAct,
  });

  final GameController controller;
  final CityProperty property;
  final bool canAct;

  @override
  Widget build(BuildContext context) {
    final isOwned = controller.player.ownsProperty(property.id);
    final price = controller.propertyPurchasePrice(property);
    final canBuy = canAct && !isOwned && controller.player.cash >= price;

    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(
          color: isOwned ? AppColors.profit : AppColors.border,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  property.name,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Kaina: ${Formatters.eur(price, decimals: 0)}  •  +${Formatters.eur(property.quarterlyPassiveIncome, decimals: 0)}/ketv.',
                  style: const TextStyle(
                    color: AppColors.profit,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (isOwned)
            const Chip(
              label: Text(
                'TAVO',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
              ),
              backgroundColor: Color(0x3322C55E),
            )
          else
            FilledButton.tonal(
              onPressed: canBuy
                  ? () {
                      final err = controller.buyCityProperty(property.id);
                      if (err != null) {
                        ScaffoldMessenger.of(context)
                            .showSnackBar(SnackBar(content: Text(err)));
                      }
                    }
                  : null,
              child: const Text('Pirkti'),
            ),
        ],
      ),
    );
  }
}
