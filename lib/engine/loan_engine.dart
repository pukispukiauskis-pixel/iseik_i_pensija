import 'dart:math';

import '../models/loan.dart';

/// Result returned when borrowing from a loan facility.
class LoanBorrowResult {
  const LoanBorrowResult({
    required this.loans,
    required this.borrowedAmount,
    this.error,
  });

  final List<Loan> loans;
  final double borrowedAmount;
  final String? error;

  bool get isSuccess => error == null;
}

/// Result returned when repaying part or all of a loan.
class LoanRepayResult {
  const LoanRepayResult({
    required this.loans,
    required this.repaidAmount,
    this.error,
  });

  final List<Loan> loans;
  final double repaidAmount;
  final String? error;

  bool get isSuccess => error == null;
}

/// Result returned when automatically covering negative cash with an emergency loan.
class EmergencyRescueResult {
  const EmergencyRescueResult({
    required this.loans,
    required this.borrowedAmount,
    required this.resultingCash,
  });

  final List<Loan> loans;
  final double borrowedAmount;
  final double resultingCash;
}

/// Manages Investment loans (up to 20,000 EUR, variable 6% base APR) and
/// Emergency rescue loans (up to 10,000 EUR, 18% APR), including quarterly interest calculation.
class LoanEngine {
  const LoanEngine();

  /// Maximum principal for Investment loans.
  static const double investmentMaxLimit = 20000.0;

  /// Baseline annual interest rate for Investment loans (6% APR, variable via macro cards).
  static const double investmentBaseAnnualRate = 0.06;

  /// Bounds for variable Investment loan annual interest rate (1%..25% APR).
  static const double minInvestmentAnnualRate = 0.01;
  static const double maxInvestmentAnnualRate = 0.25;

  /// Maximum principal for Emergency rescue loans.
  static const double emergencyMaxLimit = 10000.0;

  /// Fixed annual interest rate for Emergency rescue loans (18% APR).
  static const double emergencyAnnualRate = 0.18;

  /// Maximum borrowing limit for a given [LoanType].
  double maxLimitFor(LoanType type) {
    switch (type) {
      case LoanType.investment:
        return investmentMaxLimit;
      case LoanType.emergency:
        return emergencyMaxLimit;
    }
  }

  /// Applies a macro interest rate delta to the variable Investment loan annual rate.
  double adjustInvestmentAnnualRate(double currentAnnualRate, double delta) {
    return (currentAnnualRate + delta)
        .clamp(minInvestmentAnnualRate, maxInvestmentAnnualRate);
  }

  /// Returns the current total principal borrowed for [type].
  double balanceOf(List<Loan> loans, LoanType type) {
    return loans
        .where((loan) => loan.type == type)
        .fold(0.0, (sum, loan) => sum + loan.principal);
  }

  /// Returns the remaining available borrowing headroom for [type].
  double remainingLimit(List<Loan> loans, LoanType type) {
    return max(0.0, maxLimitFor(type) - balanceOf(loans, type));
  }

  /// Synchronizes all active Investment loans with the latest variable annual interest rate.
  List<Loan> syncInvestmentLoanRate(
    List<Loan> loans,
    double investmentAnnualRate,
  ) {
    return loans.map((loan) {
      if (loan.type == LoanType.investment) {
        return loan.copyWith(annualInterestRate: investmentAnnualRate);
      }
      return loan;
    }).toList(growable: false);
  }

  /// Calculates total quarterly interest (`principal * annualRate / 4`) across all active loans.
  double calculateQuarterlyInterest({
    required List<Loan> loans,
    required double investmentAnnualRate,
  }) {
    var total = 0.0;
    for (final loan in loans) {
      final rate = loan.type == LoanType.investment
          ? investmentAnnualRate
          : loan.annualInterestRate;
      total += loan.principal * rate / 4.0;
    }
    return total;
  }

  /// Borrows [amount] under [type], consolidating into a single active loan per [LoanType].
  LoanBorrowResult borrow({
    required List<Loan> loans,
    required LoanType type,
    required double amount,
    required double investmentAnnualRate,
  }) {
    if (amount <= 0) {
      return LoanBorrowResult(
        loans: loans,
        borrowedAmount: 0.0,
        error: 'Skolinama suma turi būti didesnė už 0 €.',
      );
    }

    final available = remainingLimit(loans, type);
    if (amount > available + 1e-6) {
      return LoanBorrowResult(
        loans: loans,
        borrowedAmount: 0.0,
        error:
            'Viršytas paskolos limitas. Liko laisvo limito: ${available.toStringAsFixed(2)} €.',
      );
    }

    final updated = List<Loan>.from(loans);
    final rate = type == LoanType.investment
        ? investmentAnnualRate
        : emergencyAnnualRate;
    final limit = maxLimitFor(type);

    final existingIdx = updated.indexWhere((loan) => loan.type == type);
    if (existingIdx >= 0) {
      final existing = updated[existingIdx];
      updated[existingIdx] = existing.copyWith(
        principal: existing.principal + amount,
        annualInterestRate: rate,
      );
    } else {
      updated.add(
        Loan(
          id: 'loan_${type.name}',
          type: type,
          title: type.displayNameLt,
          principal: amount,
          annualInterestRate: rate,
          maxLimit: limit,
        ),
      );
    }

    return LoanBorrowResult(
      loans: updated,
      borrowedAmount: amount,
    );
  }

  /// Repays up to [amount] of [type] with zero early repayment penalty.
  LoanRepayResult repay({
    required List<Loan> loans,
    required LoanType type,
    required double amount,
  }) {
    if (amount <= 0) {
      return LoanRepayResult(
        loans: loans,
        repaidAmount: 0.0,
        error: 'Grąžinama suma turi būti didesnė už 0 €.',
      );
    }

    final updated = List<Loan>.from(loans);
    final idx = updated.indexWhere((loan) => loan.type == type);
    if (idx < 0 || updated[idx].principal <= 1e-6) {
      return LoanRepayResult(
        loans: loans,
        repaidAmount: 0.0,
        error: 'Neturite aktyvios šio tipo paskolos.',
      );
    }

    final existing = updated[idx];
    final repaid = min(amount, existing.principal);
    final remainingPrincipal = existing.principal - repaid;

    if (remainingPrincipal <= 1e-6) {
      updated.removeAt(idx);
    } else {
      updated[idx] = existing.copyWith(principal: remainingPrincipal);
    }

    return LoanRepayResult(
      loans: updated,
      repaidAmount: repaid,
    );
  }

  /// Automatically draws from the Emergency loan facility (18% APR, 10,000 EUR limit)
  /// to cover negative cash at quarter end.
  EmergencyRescueResult applyEmergencyRescue({
    required List<Loan> loans,
    required double currentCash,
    required double investmentAnnualRate,
  }) {
    if (currentCash >= 0) {
      return EmergencyRescueResult(
        loans: loans,
        borrowedAmount: 0.0,
        resultingCash: currentCash,
      );
    }

    final deficit = -currentCash;
    final available = remainingLimit(loans, LoanType.emergency);
    if (available <= 1e-6) {
      return EmergencyRescueResult(
        loans: loans,
        borrowedAmount: 0.0,
        resultingCash: currentCash,
      );
    }

    final toBorrow = min(deficit, available);
    final borrowRes = borrow(
      loans: loans,
      type: LoanType.emergency,
      amount: toBorrow,
      investmentAnnualRate: investmentAnnualRate,
    );

    return EmergencyRescueResult(
      loans: borrowRes.loans,
      borrowedAmount: borrowRes.borrowedAmount,
      resultingCash: currentCash + borrowRes.borrowedAmount,
    );
  }
}
