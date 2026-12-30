/// Lithuanian currency, live price, percent, and MM:SS timer formatters.
class Formatters {
  const Formatters._();

  static String eur(double amount, {bool showSign = false, int decimals = 0}) {
    final negative = amount < 0;
    final absVal = amount.abs();
    final fixed = absVal.toStringAsFixed(decimals);
    final parts = fixed.split('.');
    final grouped = _groupThousands(parts[0]);
    final frac = parts.length > 1 ? ',${parts[1]}' : '';
    final prefix = negative ? '-' : (showSign && absVal > 0 ? '+' : '');
    return '$prefix$grouped$frac €';
  }

  static String usdPrice(double price) {
    final fixed = price.toStringAsFixed(2);
    final parts = fixed.split('.');
    return '${_groupThousands(parts[0])},${parts[1]} \$';
  }

  static String signedPercent(double value) {
    final sign = value > 0 ? '+' : '';
    return '$sign${value.toStringAsFixed(1)}%';
  }

  static String timer(double remainingSeconds) {
    final clamped = remainingSeconds.ceil().clamp(0, 3599);
    final mins = clamped ~/ 60;
    final secs = clamped % 60;
    return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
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
