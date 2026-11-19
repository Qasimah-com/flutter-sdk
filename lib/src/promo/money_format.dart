/// Latin digits, thousands separator, two decimals only when the halalas are
/// non-zero: `1,200`, `300.50`.
String formatAmount(num value) {
  final halalas = (value.abs() * 100).round();
  final whole = halalas ~/ 100;
  final frac = halalas % 100;
  final grouped = _group(whole.toString());
  final text = frac == 0
      ? grouped
      : '$grouped.${frac.toString().padLeft(2, '0')}';
  return value < 0 ? '-$text' : text;
}

/// The `amount` query value the plans endpoint expects: two decimals.
String amountParam(num value) => value.toStringAsFixed(2);

String _group(String digits) {
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    final remaining = digits.length - i;
    if (i > 0 && remaining % 3 == 0) buffer.write(',');
    buffer.write(digits[i]);
  }
  return buffer.toString();
}
