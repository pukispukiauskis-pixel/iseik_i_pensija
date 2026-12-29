import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../engine/game_controller.dart';
import '../../engine/loan_engine.dart';
import '../../models/loan.dart';
import '../app_theme.dart';
import '../formatters.dart';

/// Bank / Loans dashboard card displaying current debt, quarterly interest, limits,
/// and quick Borrow / Repay actions.
class BankLoansCard extends StatelessWidget {
  const BankLoansCard({
    super.key,
    required this.controller,
  });

  final GameController controller;

  @override
  Widget build(BuildContext context) {
    final player = controller.player;
    final totalDebt = player.totalLoanDebt;
    final quarterlyInterest = controller.quarterlyLoanInterest;
    final investBalance = player.investmentLoanBalance;
    final emergencyBalance = player.emergencyLoanBalance;
    final investRatePct = player.investmentLoanAnnualRate * 100.0;
    final isLocked = player.isGameOver;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.account_balance_rounded,
                  color: AppColors.accent,
                  size: 20,
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Bankas / Paskolos',
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: (totalDebt > 0 ? AppColors.warning : AppColors.profit)
                        .withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'Skola: ${Formatters.eur(totalDebt, decimals: 0)}',
                    style: TextStyle(
                      color:
                          totalDebt > 0 ? AppColors.warning : AppColors.profit,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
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
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Expanded(
                        child: Text(
                          'Ketvirčio palūkanos:',
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 12,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${Formatters.eur(quarterlyInterest)} / ketv.',
                        style: TextStyle(
                          color: quarterlyInterest > 0
                              ? AppColors.loss
                              : AppColors.textPrimary,
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Divider(height: 1),
                  const SizedBox(height: 6),
                  _LoanLineItem(
                    title:
                        'Investicinė (${investRatePct.toStringAsFixed(1)}% met.)',
                    balance: investBalance,
                    limit: LoanEngine.investmentMaxLimit,
                    color: AppColors.accent,
                  ),
                  const SizedBox(height: 6),
                  _LoanLineItem(
                    title: 'Greitoji / gelbėjimosi (18.0% met.)',
                    balance: emergencyBalance,
                    limit: LoanEngine.emergencyMaxLimit,
                    color: AppColors.loss,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'Palūkanos įskaičiuojamos į ketvirčio išlaidas ir didina pensijos kartelę. Grąžinimas – be baudų.',
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 11,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: isLocked
                        ? null
                        : () => showBorrowLoanDialog(
                              context: context,
                              controller: controller,
                            ),
                    icon: const Icon(Icons.add_card_rounded, size: 18),
                    label: const Text(
                      'Pasiskolinti',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: (isLocked || totalDebt <= 0)
                        ? null
                        : () => showRepayLoanDialog(
                              context: context,
                              controller: controller,
                            ),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.profit.withValues(alpha: 0.16),
                      foregroundColor: AppColors.profit,
                    ),
                    icon: const Icon(Icons.payments_rounded, size: 18),
                    label: const Text(
                      'Grąžinti',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _LoanLineItem extends StatelessWidget {
  const _LoanLineItem({
    required this.title,
    required this.balance,
    required this.limit,
    required this.color,
  });

  final String title;
  final double balance;
  final double limit;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12,
            ),
          ),
        ),
        Text(
          '${Formatters.eur(balance, decimals: 0)} / ${Formatters.eur(limit, decimals: 0)}',
          style: TextStyle(
            color: balance > 0 ? color : AppColors.textSecondary,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

/// Opens a Dark Mode modal to borrow from Investment or Emergency loan facilities.
Future<void> showBorrowLoanDialog({
  required BuildContext context,
  required GameController controller,
}) async {
  var selectedType = LoanType.investment;
  final amountController = TextEditingController(text: '5000');

  final error = await showDialog<String?>(
    context: context,
    builder: (dialogContext) {
      return StatefulBuilder(
        builder: (context, setState) {
          final remaining = controller.remainingLoanLimit(selectedType);
          final annualRate = selectedType == LoanType.investment
              ? controller.player.investmentLoanAnnualRate
              : LoanEngine.emergencyAnnualRate;
          final parsed =
              double.tryParse(amountController.text.replaceAll(',', '.')) ??
                  0.0;
          final extraQuarterlyInterest = parsed * annualRate / 4.0;

          return AlertDialog(
            backgroundColor: AppColors.surface,
            title: const Text('Pasiskolinti iš banko'),
            content: SizedBox(
              width: 400,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: ChoiceChip(
                            label: Center(
                              child: Text(
                                'Investicinė (${(controller.player.investmentLoanAnnualRate * 100).toStringAsFixed(1)}%)',
                                style: const TextStyle(fontSize: 12),
                              ),
                            ),
                            selected: selectedType == LoanType.investment,
                            onSelected: (_) => setState(
                                () => selectedType = LoanType.investment),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ChoiceChip(
                            label: const Center(
                              child: Text(
                                'Greitoji (18%)',
                                style: TextStyle(fontSize: 12),
                              ),
                            ),
                            selected: selectedType == LoanType.emergency,
                            onSelected: (_) => setState(
                                () => selectedType = LoanType.emergency),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Laisvas limitas: ${Formatters.eur(remaining)}',
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 10),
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
                        for (final preset in [1000.0, 5000.0, 10000.0, remaining])
                          if (preset > 0)
                            ActionChip(
                              label: Text(
                                preset == remaining
                                    ? 'Maks.'
                                    : Formatters.eur(preset, decimals: 0),
                              ),
                              onPressed: () {
                                amountController.text =
                                    min(preset, remaining).toStringAsFixed(0);
                                setState(() {});
                              },
                            ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Papildomos ketvirčio palūkanos: +${Formatters.eur(extraQuarterlyInterest)} / ketv.',
                      style: const TextStyle(
                        color: AppColors.warning,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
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
                onPressed: (parsed > 0 && remaining > 0)
                    ? () {
                        final res = controller.borrowLoan(
                          type: selectedType,
                          amount: parsed,
                        );
                        Navigator.of(dialogContext).pop(res);
                      }
                    : null,
                child: const Text('Patvirtinti paskolą'),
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

/// Opens a Dark Mode modal to repay part or all of an active loan without penalties.
Future<void> showRepayLoanDialog({
  required BuildContext context,
  required GameController controller,
}) async {
  final hasEmergency = controller.player.emergencyLoanBalance > 0;
  var selectedType = hasEmergency ? LoanType.emergency : LoanType.investment;
  final initialBalance = controller.player.loanBalanceOf(selectedType);
  final maxRepayInitial =
      min(initialBalance, max(0.0, controller.player.cash));
  final amountController = TextEditingController(
    text: maxRepayInitial.toStringAsFixed(2),
  );

  final error = await showDialog<String?>(
    context: context,
    builder: (dialogContext) {
      return StatefulBuilder(
        builder: (context, setState) {
          final balance = controller.player.loanBalanceOf(selectedType);
          final maxRepayable = min(balance, max(0.0, controller.player.cash));
          final parsed =
              double.tryParse(amountController.text.replaceAll(',', '.')) ??
                  0.0;

          return AlertDialog(
            backgroundColor: AppColors.surface,
            title: const Text('Grąžinti paskolą (be baudų)'),
            content: SizedBox(
              width: 400,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (controller.player.investmentLoanBalance > 0)
                          Expanded(
                            child: ChoiceChip(
                              label: const Center(child: Text('Investicinė')),
                              selected: selectedType == LoanType.investment,
                              onSelected: (_) {
                                setState(() {
                                  selectedType = LoanType.investment;
                                  final maxAmt = min(
                                    controller.player.investmentLoanBalance,
                                    max(0.0, controller.player.cash),
                                  );
                                  amountController.text =
                                      maxAmt.toStringAsFixed(2);
                                });
                              },
                            ),
                          ),
                        if (controller.player.investmentLoanBalance > 0 &&
                            controller.player.emergencyLoanBalance > 0)
                          const SizedBox(width: 8),
                        if (controller.player.emergencyLoanBalance > 0)
                          Expanded(
                            child: ChoiceChip(
                              label: const Center(child: Text('Greitoji (18%)')),
                              selected: selectedType == LoanType.emergency,
                              onSelected: (_) {
                                setState(() {
                                  selectedType = LoanType.emergency;
                                  final maxAmt = min(
                                    controller.player.emergencyLoanBalance,
                                    max(0.0, controller.player.cash),
                                  );
                                  amountController.text =
                                      maxAmt.toStringAsFixed(2);
                                });
                              },
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Skolos likutis: ${Formatters.eur(balance)}  •  Grynieji: ${Formatters.eur(controller.player.cash)}',
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: amountController,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Grąžinama suma (€)',
                        suffixText: '€',
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final pct in [0.25, 0.50, 1.0])
                          ActionChip(
                            label: Text(pct == 1.0
                                ? 'Visą (${Formatters.eur(maxRepayable, decimals: 0)})'
                                : '${(pct * 100).toInt()}%'),
                            onPressed: () {
                              amountController.text =
                                  (maxRepayable * pct).toStringAsFixed(2);
                              setState(() {});
                            },
                          ),
                      ],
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
                style:
                    FilledButton.styleFrom(backgroundColor: AppColors.profit),
                onPressed: (parsed > 0 && maxRepayable > 0)
                    ? () {
                        final res = controller.repayLoan(
                          type: selectedType,
                          amount: parsed,
                        );
                        Navigator.of(dialogContext).pop(res);
                      }
                    : null,
                child: const Text('Grąžinti'),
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
