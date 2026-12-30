import 'package:material_ui/material_ui.dart';

import '../../models/models.dart';
import '../app_theme.dart';
import '../formatters.dart';

/// Displays a clear Dark Mode breakdown whenever the player crosses or lands on tile 0 (STARTAS / ALGA).
Future<void> showQuarterSummaryDialog({
  required BuildContext context,
  required QuarterSummary summary,
  required double currentExpenses,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => QuarterSummaryDialog(
      summary: summary,
      currentExpenses: currentExpenses,
    ),
  );
}

/// Dark Mode summary dialog showing salary, passive income, expenses, net cashflow, and new market phase.
class QuarterSummaryDialog extends StatelessWidget {
  const QuarterSummaryDialog({
    super.key,
    required this.summary,
    required this.currentExpenses,
  });

  final QuarterSummary summary;
  final double currentExpenses;

  @override
  Widget build(BuildContext context) {
    final phaseColor = AppColors.phaseColor(summary.marketPhase);
    final totalOutflow = summary.expensesPaid +
        summary.loanPaymentsPaid +
        summary.taxPaid;
    final netChange =
        summary.salaryReceived + summary.passiveIncomeReceived - totalOutflow;
    final netColor = netChange >= 0 ? AppColors.profit : AppColors.loss;

    return AlertDialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: AppColors.profit.withValues(alpha: 0.65),
          width: 1.4,
        ),
      ),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.profit.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.flag_rounded,
              color: AppColors.profit,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'STARTAS / KETVIRČIO SUVESTINĖ',
                  style: TextStyle(
                    color: AppColors.profit,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.7,
                  ),
                ),
                Text(
                  'Užbaigtas ketvirtis #${summary.resolvedQuarter}',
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
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.surfaceElevated,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                children: [
                  _SummaryLine(
                    label: 'Gauta alga',
                    value: Formatters.eur(summary.salaryReceived, showSign: true),
                    valueColor: AppColors.profit,
                  ),
                  const SizedBox(height: 6),
                  _SummaryLine(
                    label: 'Pasyvios pajamos',
                    value: Formatters.eur(
                      summary.passiveIncomeReceived,
                      showSign: true,
                    ),
                    valueColor: AppColors.profit,
                  ),
                  const SizedBox(height: 6),
                  _SummaryLine(
                    label: summary.inflationApplied
                        ? 'Būtinosios išlaidos (+4% Q4 infl.)'
                        : 'Būtinosios išlaidos',
                    value: '-${Formatters.eur(summary.expensesPaid)}',
                    valueColor: AppColors.loss,
                  ),
                  if (summary.loanPaymentsPaid > 0) ...[
                    const SizedBox(height: 6),
                    _SummaryLine(
                      label: 'Paskolų palūkanos',
                      value: '-${Formatters.eur(summary.loanPaymentsPaid)}',
                      valueColor: AppColors.warning,
                    ),
                  ],
                  if (summary.taxPaid > 0) ...[
                    const SizedBox(height: 6),
                    _SummaryLine(
                      label: 'Q4 pelno mokestis (15%)',
                      value: '-${Formatters.eur(summary.taxPaid)}',
                      valueColor: AppColors.warning,
                    ),
                  ],
                  const Divider(height: 16),
                  _SummaryLine(
                    label: 'Grynasis ketvirčio pokytis',
                    value: Formatters.eur(netChange, showSign: true),
                    valueColor: netColor,
                    isBold: true,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: phaseColor.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: phaseColor.withValues(alpha: 0.65)),
              ),
              child: Row(
                children: [
                  Icon(Icons.show_chart_rounded, size: 18, color: phaseColor),
                  const SizedBox(width: 8),
                  const Text(
                    'Nauja rinkos fazė:',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      summary.marketPhase.displayNameLt,
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        color: phaseColor,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (summary.inflationApplied) ...[
              const SizedBox(height: 8),
              Text(
                'Po Q4 infliacijos naujos būtinosios išlaidos: ${Formatters.eur(currentExpenses)} / ketv.',
                style: const TextStyle(
                  color: AppColors.warning,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            if (summary.burnoutTriggered) ...[
              const SizedBox(height: 8),
              const Text(
                '⚠ Perdegimas: dėl < 20% energijos naujame ketvirtyje gautas tik 1 veiksmų taškas.',
                style: TextStyle(
                  color: AppColors.loss,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.profit,
              foregroundColor: const Color(0xFF04140B),
              padding: const EdgeInsets.symmetric(vertical: 12),
            ),
            child: const Text(
              'Tęsti',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
            ),
          ),
        ),
      ],
    );
  }
}

class _SummaryLine extends StatelessWidget {
  const _SummaryLine({
    required this.label,
    required this.value,
    required this.valueColor,
    this.isBold = false,
  });

  final String label;
  final String value;
  final Color valueColor;
  final bool isBold;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              color: isBold ? AppColors.textPrimary : AppColors.textSecondary,
              fontSize: isBold ? 13 : 12,
              fontWeight: isBold ? FontWeight.w800 : FontWeight.w500,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          value,
          style: TextStyle(
            color: valueColor,
            fontSize: isBold ? 14 : 13,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}
