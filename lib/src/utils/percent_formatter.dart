/// Formats [covered] / [total] as a percentage with two decimals, truncated
/// rather than rounded (e.g. `79.99` for 79.996%).
///
/// Truncating keeps the printed value consistent with a minimum check: a
/// coverage just below 80% is never shown as `80.00`. Uses integer math, so
/// 29 of 100 is exactly `29.00`. Returns `0.00` when [total] is zero.
String formatPercent(int covered, int total) {
  if (total <= 0) return '0.00';
  final hundredths = covered * 10000 ~/ total;
  final whole = hundredths ~/ 100;
  final fraction = (hundredths % 100).toString().padLeft(2, '0');
  return '$whole.$fraction';
}

/// Formats a user-given minimum percentage: `80` for 80.0, `75.5` for 75.5.
String formatMinimum(double value) =>
    value == value.roundToDouble() ? value.toInt().toString() : '$value';
