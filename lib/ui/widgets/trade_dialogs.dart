import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../engine/futures_engine.dart';
import '../../engine/game_controller.dart';
import '../../models/asset.dart';
import '../../models/futures_position.dart';
import '../app_theme.dart';
import '../formatters.dart';

/// Opens a dialog to buy spot units of [asset] by EUR amount.
Future<void> showSpotBuyDialog({
  required BuildContext context,
  required GameController controller,
  required Asset asset,
}) async {
  final amountController = TextEditingController(
    text: min(1000.0, max(0.0, controller.player.cash)).toStringAsFixed(0),
  );
  final maxCash = max(0.0, controller.player.cash);

  final error = await showDialog<String?>(
    context: context,
    builder: (dialogContext) {
      return StatefulBuilder(
        builder: (context, setState) {
          final parsed =
              double.tryParse(amountController.text.replaceAll(',', '.')) ??
                  0.0;
          final estimatedUnits = asset.price > 0 ? parsed / asset.price : 0.0;

          return AlertDialog(
            backgroundColor: AppColors.surface,
            title: Text('Pirkti ${asset.name} (Spot)'),
            content: SizedBox(
              width: 380,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Kaina: ${Formatters.eur(asset.price)}  •  Grynieji: ${Formatters.eur(maxCash)}',
                    style: const TextStyle(
                        color: AppColors.textSecondary, fontSize: 13),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: amountController,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Suma (€)',
                      suffixText: '€',
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final preset in [500.0, 1000.0, 2500.0, maxCash])
                        ActionChip(
                          label: Text(
                            preset == maxCash
                                ? 'Visi'
                                : Formatters.eur(preset, decimals: 0),
                          ),
                          onPressed: () {
                            amountController.text =
                                min(preset, maxCash).toStringAsFixed(2);
                            setState(() {});
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Gausite: ${Formatters.quantity(estimatedUnits)} vnt.',
                    style: const TextStyle(
                      color: AppColors.accent,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop('__cancel__'),
                child: const Text('Atšaukti'),
              ),
              FilledButton(
                onPressed: parsed > 0
                    ? () {
                        final res = controller.buySpotByAmount(
                          assetId: asset.id,
                          amountEur: parsed,
                        );
                        Navigator.of(dialogContext).pop(res);
                      }
                    : null,
                child: const Text('Patvirtinti pirkimą'),
              ),
            ],
          );
        },
      );
    },
  );

  amountController.dispose();
  if (error != null && error != '__cancel__' && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error)));
  }
}

/// Opens a dialog to sell spot holdings of [asset].
Future<void> showSpotSellDialog({
  required BuildContext context,
  required GameController controller,
  required Asset asset,
}) async {
  final ownedQty = controller.player.quantityOf(asset.id);
  var fraction = 1.0;

  final error = await showDialog<String?>(
    context: context,
    builder: (dialogContext) {
      return StatefulBuilder(
        builder: (context, setState) {
          final unitsToSell = ownedQty * fraction;
          final proceeds = unitsToSell * asset.price;

          return AlertDialog(
            backgroundColor: AppColors.surface,
            title: Text('Parduoti ${asset.name} (Spot)'),
            content: SizedBox(
              width: 380,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Turima: ${Formatters.quantity(ownedQty)} vnt. (${Formatters.eur(ownedQty * asset.price)})',
                    style: const TextStyle(
                        color: AppColors.textSecondary, fontSize: 13),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final pct in [0.25, 0.50, 0.75, 1.0])
                        ChoiceChip(
                          label: Text('${(pct * 100).toInt()}%'),
                          selected: fraction == pct,
                          onSelected: (_) => setState(() => fraction = pct),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Parduodamas kiekis: ${Formatters.quantity(unitsToSell)} vnt.',
                    style: const TextStyle(color: AppColors.textPrimary),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Gausite į sąskaitą: ${Formatters.eur(proceeds)}',
                    style: const TextStyle(
                      color: AppColors.profit,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop('__cancel__'),
                child: const Text('Atšaukti'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: AppColors.loss),
                onPressed: () {
                  final res = fraction >= 0.999
                      ? controller.sellSpotAll(assetId: asset.id)
                      : controller.sellSpotUnits(
                          assetId: asset.id,
                          units: unitsToSell,
                        );
                  Navigator.of(dialogContext).pop(res);
                },
                child: const Text('Parduoti'),
              ),
            ],
          );
        },
      );
    },
  );

  if (error != null && error != '__cancel__' && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error)));
  }
}

/// Opens a dialog to configure and open an isolated-margin Futures position.
Future<void> showOpenFuturesDialog({
  required BuildContext context,
  required GameController controller,
  required Asset asset,
}) async {
  var selectedSide = PositionSide.long;
  var selectedLeverage = 3;
  final marginController = TextEditingController(
    text: min(500.0, max(0.0, controller.player.cash)).toStringAsFixed(0),
  );

  final error = await showDialog<String?>(
    context: context,
    builder: (dialogContext) {
      return StatefulBuilder(
        builder: (context, setState) {
          final margin =
              double.tryParse(marginController.text.replaceAll(',', '.')) ??
                  0.0;
          final notional = margin * selectedLeverage;
          final openFee = controller.futuresEngine.calculateFee(notional);
          final totalRequired = margin + openFee;
          final quantity = asset.price > 0 ? notional / asset.price : 0.0;

          final previewLiq = (margin > 0 && quantity > 0)
              ? controller.futuresEngine.calculateLiquidationPrice(
                  side: selectedSide,
                  entryPrice: asset.price,
                  quantity: quantity,
                  margin: margin,
                )
              : 0.0;

          return AlertDialog(
            backgroundColor: AppColors.surface,
            title: Text('Atidaryti Futures: ${asset.name}'),
            content: SizedBox(
              width: 420,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Dabartinė kaina: ${Formatters.eur(asset.price)}  •  Isolated Margin',
                      style: const TextStyle(
                          color: AppColors.textSecondary, fontSize: 12),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: ChoiceChip(
                            label: const Center(child: Text('ILGA (Long)')),
                            selected: selectedSide == PositionSide.long,
                            selectedColor:
                                AppColors.profit.withValues(alpha: 0.25),
                            onSelected: (_) =>
                                setState(() => selectedSide = PositionSide.long),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ChoiceChip(
                            label: const Center(child: Text('TRUMPA (Short)')),
                            selected: selectedSide == PositionSide.short,
                            selectedColor:
                                AppColors.loss.withValues(alpha: 0.25),
                            onSelected: (_) => setState(
                                () => selectedSide = PositionSide.short),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Svertas (Leverage):',
                      style: TextStyle(
                          color: AppColors.textSecondary, fontSize: 12),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final lev in FuturesEngine.allowedLeverages)
                          ChoiceChip(
                            label: Text('${lev}x'),
                            selected: selectedLeverage == lev,
                            onSelected: (_) =>
                                setState(() => selectedLeverage = lev),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: marginController,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Marža (€)',
                        suffixText: '€',
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceElevated,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Pozicijos dydis (Notional): ${Formatters.eur(notional)}',
                            style: const TextStyle(
                                color: AppColors.textPrimary, fontSize: 12),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Atidarymo mokestis (0.06%): ${Formatters.eur(openFee)}',
                            style: const TextStyle(
                                color: AppColors.textSecondary, fontSize: 12),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Iš viso reikės grynųjų: ${Formatters.eur(totalRequired)}',
                            style: const TextStyle(
                                color: AppColors.accent,
                                fontSize: 12,
                                fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Pradinė likvidacijos kaina: ${Formatters.eur(previewLiq)}',
                            style: const TextStyle(
                                color: AppColors.warning,
                                fontSize: 13,
                                fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Pastaba: kas ketvirtį iš maržos nuskaičiuojamas 1.5% funding mokestis.',
                            style: TextStyle(
                                color: AppColors.textSecondary, fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop('__cancel__'),
                child: const Text('Atšaukti'),
              ),
              FilledButton(
                onPressed: margin > 0
                    ? () {
                        final res = controller.openFuturesPosition(
                          assetId: asset.id,
                          side: selectedSide,
                          margin: margin,
                          leverage: selectedLeverage,
                        );
                        Navigator.of(dialogContext).pop(res);
                      }
                    : null,
                child: const Text('Atidaryti poziciją'),
              ),
            ],
          );
        },
      );
    },
  );

  marginController.dispose();
  if (error != null && error != '__cancel__' && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error)));
  }
}
