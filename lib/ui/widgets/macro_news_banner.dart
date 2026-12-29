import 'package:material_ui/material_ui.dart';

import '../../models/game_event.dart';
import '../app_theme.dart';
import '../formatters.dart';

/// Compact top banner showing the current quarter's Macroeconomic news card.
class MacroNewsBanner extends StatelessWidget {
  const MacroNewsBanner({
    super.key,
    required this.event,
  });

  final GameEvent event;

  @override
  Widget build(BuildContext context) {
    final badges = _buildEffectBadges(event);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.accent.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.accent.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: const [
              Icon(
                Icons.newspaper_rounded,
                size: 16,
                color: AppColors.accent,
              ),
              SizedBox(width: 6),
              Text(
                'Šio ketvirčio naujiena',
                style: TextStyle(
                  color: AppColors.accent,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            event.title,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 14,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            event.description,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12,
            ),
          ),
          if (badges.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: badges,
            ),
          ],
        ],
      ),
    );
  }

  List<Widget> _buildEffectBadges(GameEvent event) {
    final result = <Widget>[];
    const labels = <String, String>{
      'sp500_etf': 'S&P 500',
      'btc': 'BTC',
      'gov_bonds': 'Obligacijos',
      'reit_fund': 'NT fondas',
      '*': 'Visa rinka',
    };

    for (final entry in event.assetPriceModifiers.entries) {
      final pct = entry.value * 100.0;
      final color = pct >= 0 ? AppColors.profit : AppColors.loss;
      final name = labels[entry.key] ?? entry.key;
      result.add(
        _EffectBadge(
          text: '$name ${Formatters.percent(pct, decimals: 0)}',
          color: color,
        ),
      );
    }

    if (event.loanRateDelta != 0) {
      final pct = event.loanRateDelta * 100.0;
      final color = pct > 0 ? AppColors.warning : AppColors.profit;
      result.add(
        _EffectBadge(
          text:
              'Paskolų palūkanos ${Formatters.percent(pct, decimals: 1)}',
          color: color,
        ),
      );
    }

    if (event.forcedPhase != null) {
      result.add(
        _EffectBadge(
          text: 'Fazė: ${event.forcedPhase!.displayNameLt}',
          color: AppColors.phaseColor(event.forcedPhase!),
        ),
      );
    }

    return result;
  }
}

class _EffectBadge extends StatelessWidget {
  const _EffectBadge({
    required this.text,
    required this.color,
  });

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
