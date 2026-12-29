import 'package:material_ui/material_ui.dart';

import '../../engine/game_controller.dart';
import '../../models/game_event.dart';
import '../app_theme.dart';
import '../formatters.dart';

/// Displays the pending Life Event card in a clean Dark Mode AlertDialog.
/// Blocks accidental barrier dismissal so the player must make an explicit decision.
Future<void> showLifeEventDialog({
  required BuildContext context,
  required GameController controller,
  required GameEvent event,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => _LifeEventAlertDialog(
      controller: controller,
      event: event,
    ),
  );
}

class _LifeEventAlertDialog extends StatelessWidget {
  const _LifeEventAlertDialog({
    required this.controller,
    required this.event,
  });

  final GameController controller;
  final GameEvent event;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.border, width: 1.2),
      ),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.purple.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.event_note_rounded,
              color: AppColors.purple,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'GYVENIMO ĮVYKIS',
                  style: TextStyle(
                    color: AppColors.purple,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  event.title,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              event.description,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 14,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 16),
            if (!event.isChoiceCard) ...[
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _simpleEffectChips(event),
              ),
              const SizedBox(height: 18),
              FilledButton(
                onPressed: () {
                  controller.resolveLifeEvent();
                  Navigator.of(context).pop();
                },
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                child: const Text(
                  'Priimti ir tęsti',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ] else ...[
              for (var i = 0; i < event.choices.length; i++) ...[
                _ChoiceButton(
                  choice: event.choices[i],
                  isPrimary: i == 0,
                  onTap: () {
                    controller.resolveLifeEvent(choiceId: event.choices[i].id);
                    Navigator.of(context).pop();
                  },
                ),
                if (i < event.choices.length - 1) const SizedBox(height: 10),
              ],
            ],
          ],
        ),
      ),
    );
  }

  List<Widget> _simpleEffectChips(GameEvent event) {
    final chips = <Widget>[];
    if (event.cashDelta != 0) {
      final isGain = event.cashDelta > 0;
      chips.add(
        _DeltaPill(
          text: 'Grynieji: ${Formatters.eur(event.cashDelta, showSign: true)}',
          color: isGain ? AppColors.profit : AppColors.loss,
        ),
      );
    }
    if (event.salaryDelta != 0) {
      final isGain = event.salaryDelta > 0;
      chips.add(
        _DeltaPill(
          text:
              'Atlyginimas: ${Formatters.eur(event.salaryDelta, showSign: true)} / ketv.',
          color: isGain ? AppColors.profit : AppColors.loss,
        ),
      );
    }
    if (event.expensesDelta != 0) {
      final isBetter = event.expensesDelta < 0;
      chips.add(
        _DeltaPill(
          text:
              'Išlaidos: ${Formatters.eur(event.expensesDelta, showSign: true)} / ketv.',
          color: isBetter ? AppColors.profit : AppColors.loss,
        ),
      );
    }
    if (event.energyDelta != 0) {
      final isGain = event.energyDelta > 0;
      chips.add(
        _DeltaPill(
          text:
              'Energija: ${event.energyDelta > 0 ? '+' : ''}${event.energyDelta}%',
          color: isGain ? AppColors.accent : AppColors.warning,
        ),
      );
    }
    return chips;
  }
}

class _ChoiceButton extends StatelessWidget {
  const _ChoiceButton({
    required this.choice,
    required this.isPrimary,
    required this.onTap,
  });

  final EventChoice choice;
  final bool isPrimary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    if (isPrimary) {
      return FilledButton(
        onPressed: onTap,
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.accent,
          foregroundColor: const Color(0xFF04131E),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          alignment: Alignment.centerLeft,
        ),
        child: Text(
          choice.label,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
        ),
      );
    }

    return OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.textPrimary,
        side: const BorderSide(color: AppColors.border, width: 1.2),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        alignment: Alignment.centerLeft,
      ),
      child: Text(
        choice.label,
        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
      ),
    );
  }
}

class _DeltaPill extends StatelessWidget {
  const _DeltaPill({
    required this.text,
    required this.color,
  });

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.55)),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
