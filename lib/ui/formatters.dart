/// Formatting utilities for Lithuanian EUR amounts and multipliers.
class Formatters {
  const Formatters._();

  static String eur(double amount, {bool showSign = false}) {
    final negative = amount < 0;
    final rounded = amount.abs().round().toString();
    final grouped = _groupThousands(rounded);
    final prefix = negative ? '-' : (showSign && amount > 0 ? '+' : '');
    return '$prefix$grouped €';
  }

  static String mult(double value) {
    if (value == value.roundToDouble()) {
      return '×${value.toStringAsFixed(1)}';
    }
    final formatted = value.toStringAsFixed(2);
    return formatted.endsWith('0')
        ? '×${formatted.substring(0, formatted.length - 1)}'
        : '×$formatted';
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
