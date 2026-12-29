/// Types of credit facilities available in the Bank / Loans system.
enum LoanType {
  investment,
  emergency;

  /// Lithuanian display name shown in the UI.
  String get displayNameLt {
    switch (this) {
      case LoanType.investment:
        return 'Investicinė paskola';
      case LoanType.emergency:
        return 'Greitoji / gelbėjimosi paskola';
    }
  }

  String toJson() => name;

  static LoanType fromJson(String? value) {
    return LoanType.values.firstWhere(
      (type) => type.name == value,
      orElse: () => LoanType.investment,
    );
  }
}

/// Represents an active loan obligation whose interest is charged quarterly.
class Loan {
  const Loan({
    required this.id,
    required this.type,
    required this.title,
    required this.principal,
    required this.annualInterestRate,
    required this.maxLimit,
  });

  final String id;
  final LoanType type;

  /// Lithuanian label describing the loan.
  final String title;

  /// Remaining unpaid principal in EUR.
  final double principal;

  /// Annual interest rate as a decimal (e.g., 0.06 = 6% APR, 0.18 = 18% APR).
  final double annualInterestRate;

  /// Maximum borrowing ceiling for this loan type in EUR.
  final double maxLimit;

  /// Quarterly interest rate (annual rate divided by 4 quarters).
  double get quarterlyInterestRate => annualInterestRate / 4.0;

  /// Interest charged per quarter in EUR (`principal * annualInterestRate / 4`).
  double get quarterlyInterest => principal * annualInterestRate / 4.0;

  Loan copyWith({
    String? id,
    LoanType? type,
    String? title,
    double? principal,
    double? annualInterestRate,
    double? maxLimit,
  }) {
    return Loan(
      id: id ?? this.id,
      type: type ?? this.type,
      title: title ?? this.title,
      principal: principal ?? this.principal,
      annualInterestRate: annualInterestRate ?? this.annualInterestRate,
      maxLimit: maxLimit ?? this.maxLimit,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'type': type.toJson(),
      'title': title,
      'principal': principal,
      'annualInterestRate': annualInterestRate,
      'maxLimit': maxLimit,
    };
  }

  factory Loan.fromJson(Map<String, dynamic> json) {
    return Loan(
      id: json['id'] as String,
      type: LoanType.fromJson(json['type'] as String?),
      title: json['title'] as String,
      principal: (json['principal'] as num).toDouble(),
      annualInterestRate: (json['annualInterestRate'] as num).toDouble(),
      maxLimit: (json['maxLimit'] as num).toDouble(),
    );
  }
}
