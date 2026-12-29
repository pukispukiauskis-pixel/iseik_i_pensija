/// Utility functions for formatting Lithuanian currency, percentages, and quantities.
class Formatters {
  const Formatters._();

  /// Formats [amount] in EUR with space thousands separator (e.g. `5 000,00 €`).
  static String eur(double amount, {int decimals = 2, bool showSign = false}) {
    final isNegative = amount < 0;
    final absVal = amount.abs();
    final fixed = absVal.toStringAsFixed(decimals);
    final parts = fixed.split('.');
    final intPart = _groupThousands(parts[0]);
    final fracPart = parts.length > 1 ? ',${parts[1]}' : '';

    final prefix = isNegative
        ? '-'
        : (showSign && absVal > 0 ? '+' : '');
    return '$prefix$intPart$fracPart €';
  }

  /// Formats [value] as a signed percentage (e.g. `+4.25%` or `-1.80%`).
  static String percent(double value, {int decimals = 2, bool showSign = true}) {
    final sign = showSign && value > 0 ? '+' : '';
    return '$sign${value.toStringAsFixed(decimals)}%';
  }

  /// Formats asset unit quantity cleanly based on magnitude.
  static String quantity(double qty) {
    if (qty == 0) return '0';
    if (qty.abs() >= 100) return qty.toStringAsFixed(2);
    if (qty.abs() >= 1) return qty.toStringAsFixed(3);
    return qty.toStringAsFixed(5);
  }

  static String _groupThousands(String digits) {
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      final remaining = digits.length - i;
      buffer.write(digits[i]);
      if (remaining > 1 && remaining % 3 == 1) {
        buffer.write(' ');
      }
    }
    return buffer.toString();
  }
}
