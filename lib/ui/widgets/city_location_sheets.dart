import 'package:material_ui/material_ui.dart';

import '../../engine/game_controller.dart';
import '../../models/models.dart';
import '../app_theme.dart';
import '../formatters.dart';
import 'bank_loans_card.dart';
import 'city_map_canvas.dart';

/// Opens the interactive BottomSheet for whichever city building the player walked to.
Future<void> showCityLocationSheet({
  required BuildContext context,
  required GameController controller,
  required CityLocationSpec location,
  required VoidCallback onOpenTerminal,
  required VoidCallback onAdvanceQuarter,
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
          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 22),
              child: _buildSheetContent(
                context: sheetContext,
                controller: controller,
                location: location,
                onOpenTerminal: onOpenTerminal,
                onAdvanceQuarter: onAdvanceQuarter,
              ),
            ),
          );
        },
      );
    },
  );
}

Widget _buildSheetContent({
  required BuildContext context,
  required GameController controller,
  required CityLocationSpec location,
  required VoidCallback onOpenTerminal,
  required VoidCallback onAdvanceQuarter,
}) {
  if (location.propertyId != null) {
    final property = controller.propertyById(location.propertyId!);
    if (property != null) {
      return _PropertyLocationContent(
        controller: controller,
        property: property,
      );
    }
  }

  switch (location.id) {
    case 'home':
      return _LocationSheetScaffold(
        icon: Icons.home_rounded,
        accent: location.accentColor,
        title: 'Tavo Butas (Namai)',
        description:
            'Čia gali nemokamai pailsėti savaitgalį arba atsidaryti savo Išmanųjį prekybos terminalą (akcijos, kripto, Futures ir grafikai).',
        children: [
          _SheetActionButton(
            icon: Icons.weekend_rounded,
            title: 'Poilsis namuose (Laisvas savaitgalis)',
            subtitle: '0 € | +15% Energ. | -1 veiksmų taškas',
            accent: AppColors.profit,
            enabled:
                controller.canPerformPlayerAction(PlayerActionType.weekendRest),
            onTap: () => _executeAction(
              context,
              controller,
              PlayerActionType.weekendRest,
            ),
          ),
          const SizedBox(height: 10),
          _SheetActionButton(
            icon: Icons.smartphone_rounded,
            title: 'Atidaryti Išmanųjį prekybos terminalą',
            subtitle: 'Portfelis, S&P 500, BTC, obligacijos, Futures ir grafikai',
            accent: AppColors.accent,
            enabled: true,
            onTap: () {
              Navigator.of(context).pop();
              onOpenTerminal();
            },
          ),
        ],
      );

    case 'office':
      final canNext = !controller.player.isGameOver &&
          !controller.player.hasPendingLifeEvent;
      return _LocationSheetScaffold(
        icon: Icons.business_center_rounded,
        accent: location.accentColor,
        title: 'Biuras (Darbovietė)',
        description:
            'Tavo dabartinis ketvirčio atlyginimas: ${Formatters.eur(controller.player.quarterlySalary, decimals: 0)}. Čia gali paimti viršvalandžius arba užbaigti šį sezoną.',
        children: [
          _SheetActionButton(
            icon: Icons.work_outline_rounded,
            title: 'Papildomas darbas / Viršvalandžiai (Freelance)',
            subtitle: '+1 000 € | -20% Energ. | -1 veiksmų taškas',
            accent: AppColors.profit,
            enabled:
                controller.canPerformPlayerAction(PlayerActionType.freelance),
            onTap: () => _executeAction(
              context,
              controller,
              PlayerActionType.freelance,
            ),
          ),
          const SizedBox(height: 10),
          _SheetActionButton(
            icon: Icons.fast_forward_rounded,
            title: 'Užbaigti sezoną (Kitas ketvirtis)',
            subtitle: 'Gauti atlyginimą, pasyvias pajamas ir pereiti į kitą ketvirtį',
            accent: AppColors.accent,
            enabled: canNext,
            onTap: () {
              Navigator.of(context).pop();
              onAdvanceQuarter();
            },
          ),
        ],
      );

    case 'academy':
      return _LocationSheetScaffold(
        icon: Icons.school_rounded,
        accent: location.accentColor,
        title: 'Akademija',
        description:
            'Investuok į savo įgūdžius: kiekvieni mokymai visam laikui padidina tavo ketvirčio atlyginimą +350 €.',
        children: [
          _SheetActionButton(
            icon: Icons.trending_up_rounded,
            title: 'Kvalifikacijos kėlimas',
            subtitle: '-1 000 € | -15% Energ. | +350 €/ketv. atlyginimui | -1 v.t.',
            accent: AppColors.purple,
            enabled:
                controller.canPerformPlayerAction(PlayerActionType.upskill),
            onTap: () => _executeAction(
              context,
              controller,
              PlayerActionType.upskill,
            ),
          ),
        ],
      );

    case 'bank':
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.account_balance_rounded, color: location.accentColor),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Miesto Bankas',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close_rounded,
                    color: AppColors.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: 8),
          BankLoansCard(controller: controller),
        ],
      );

    case 'park':
    default:
      return _LocationSheetScaffold(
        icon: Icons.park_rounded,
        accent: location.accentColor,
        title: 'Parkas / Sporto klubas',
        description:
            'Atgauk energiją ir išvenk perdegimo baudos (kai energija < 20%, kitą ketvirtį gauni tik 1 veiksmų tašką).',
        children: [
          _SheetActionButton(
            icon: Icons.beach_access_rounded,
            title: 'Atostogos / Kokybiškas poilsis',
            subtitle: '-400 € | +35% Energ. | -1 veiksmų taškas',
            accent: AppColors.accent,
            enabled:
                controller.canPerformPlayerAction(PlayerActionType.vacation),
            onTap: () => _executeAction(
              context,
              controller,
              PlayerActionType.vacation,
            ),
          ),
          const SizedBox(height: 10),
          _SheetActionButton(
            icon: Icons.directions_walk_rounded,
            title: 'Laisvas savaitgalis parke',
            subtitle: '0 € | +15% Energ. | -1 veiksmų taškas',
            accent: AppColors.profit,
            enabled:
                controller.canPerformPlayerAction(PlayerActionType.weekendRest),
            onTap: () => _executeAction(
              context,
              controller,
              PlayerActionType.weekendRest,
            ),
          ),
        ],
      );
  }
}

void _executeAction(
  BuildContext context,
  GameController controller,
  PlayerActionType actionType,
) {
  final err = controller.performPlayerAction(actionType);
  if (err != null) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
  } else {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Atlikta: ${actionType.definition.title} (${actionType.definition.impactSummary})',
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }
}

class _PropertyLocationContent extends StatelessWidget {
  const _PropertyLocationContent({
    required this.controller,
    required this.property,
  });

  final GameController controller;
  final CityProperty property;

  @override
  Widget build(BuildContext context) {
    final player = controller.player;
    final isOwned = player.ownsProperty(property.id);
    final isCrisis = controller.marketPhase == MarketPhase.crisis;
    final purchasePrice = controller.propertyPurchasePrice(property);
    final sellPrice = controller.propertySellPrice(property);
    final canAct = !player.isGameOver &&
        !player.hasPendingLifeEvent &&
        player.actionPoints > 0;
    final canBuy = canAct && !isOwned && player.cash >= purchasePrice;
    final accent = isOwned
        ? Color(player.profile.avatarStyle.colorHex)
        : (isCrisis ? AppColors.loss : AppColors.accent);

    return _LocationSheetScaffold(
      icon: isOwned ? Icons.verified_rounded : Icons.apartment_rounded,
      accent: accent,
      title: property.name,
      description: property.description,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.surfaceElevated,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border),
          ),
          child: Wrap(
            spacing: 16,
            runSpacing: 8,
            children: [
              _StatPair(
                label: isCrisis && !isOwned ? 'Krizės kaina (-20%)' : 'Kaina',
                value: Formatters.eur(purchasePrice, decimals: 0),
                color: isCrisis && !isOwned
                    ? AppColors.loss
                    : AppColors.textPrimary,
              ),
              _StatPair(
                label: 'Pasyvios pajamos',
                value:
                    '+${Formatters.eur(property.quarterlyPassiveIncome, decimals: 0)} / ketv.',
                color: AppColors.profit,
              ),
              _StatPair(
                label: 'Metinis pajamingumas',
                value: '${property.annualYieldPercent.toStringAsFixed(1)}%',
                color: AppColors.accent,
              ),
              _StatPair(
                label: 'Statusas',
                value: isOwned ? 'Tavo nuosavybė' : 'Parduodamas',
                color: isOwned ? accent : AppColors.textSecondary,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (!isOwned)
          _SheetActionButton(
            icon: Icons.shopping_bag_rounded,
            title:
                'Įsigyti pastatą (${Formatters.eur(purchasePrice, decimals: 0)})',
            subtitle:
                '+${Formatters.eur(property.quarterlyPassiveIncome, decimals: 0)}/ketv. pasyvių pajamų | -1 veiksmų taškas',
            accent: AppColors.profit,
            enabled: canBuy,
            onTap: () {
              final err = controller.buyCityProperty(property.id);
              if (err != null) {
                ScaffoldMessenger.of(context)
                    .showSnackBar(SnackBar(content: Text(err)));
              } else {
                Navigator.of(context).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      'Sveikiname! Įsigijote „${property.name}“ (+${Formatters.eur(property.quarterlyPassiveIncome, decimals: 0)}/ketv.)',
                    ),
                  ),
                );
              }
            },
          )
        else
          _SheetActionButton(
            icon: Icons.sell_rounded,
            title:
                'Parduoti pastatą (${Formatters.eur(sellPrice, decimals: 0)})',
            subtitle: 'Greitas pardavimas už 90% rinkos vertės | -1 veiksmų taškas',
            accent: AppColors.loss,
            enabled: canAct,
            onTap: () {
              final err = controller.sellCityProperty(property.id);
              if (err != null) {
                ScaffoldMessenger.of(context)
                    .showSnackBar(SnackBar(content: Text(err)));
              } else {
                Navigator.of(context).pop();
              }
            },
          ),
      ],
    );
  }
}

class _LocationSheetScaffold extends StatelessWidget {
  const _LocationSheetScaffold({
    required this.icon,
    required this.accent,
    required this.title,
    required this.description,
    required this.children,
  });

  final IconData icon;
  final Color accent;
  final String title;
  final String description;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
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
              child: Icon(icon, color: accent, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            IconButton(
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.close_rounded,
                  color: AppColors.textSecondary),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          description,
          style: const TextStyle(
            color: AppColors.textSecondary,
            fontSize: 13,
            height: 1.35,
          ),
        ),
        const SizedBox(height: 14),
        ...children,
      ],
    );
  }
}

class _SheetActionButton extends StatelessWidget {
  const _SheetActionButton({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.accent,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color accent;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled ? 1.0 : 0.42,
      child: Material(
        color: AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: enabled
                    ? accent.withValues(alpha: 0.55)
                    : AppColors.border,
              ),
            ),
            child: Row(
              children: [
                Icon(icon, color: accent, size: 22),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: TextStyle(
                          color: accent,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatPair extends StatelessWidget {
  const _StatPair({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 11),
        ),
        Text(
          value,
          style: TextStyle(
            color: color,
            fontSize: 14,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}
