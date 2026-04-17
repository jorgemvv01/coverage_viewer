/// Configuration for coverage color thresholds.
///
/// Defines two boundaries that split coverage percentages into three
/// color-coded levels: **high** (green), **medium** (orange), and **low** (red).
///
/// Defaults: green ≥ 80 %, orange 60 – 79 %, red < 60 %.
class CoverageThresholds {
  /// Minimum percentage to be considered **high** coverage (green).
  final double high;

  /// Minimum percentage to be considered **medium** coverage (orange).
  final double medium;

  static const String _greenColor = '#2ecc71';
  static const String _orangeColor = '#f39c12';
  static const String _redColor = '#e74c3c';

  /// Creates a [CoverageThresholds] instance.
  ///
  /// [high] must be greater than [medium], both must be > 0,
  /// and [high] must be ≤ 100.
  CoverageThresholds({
    this.high = 80,
    this.medium = 60,
  }) {
    if (high <= 0 || medium <= 0) {
      throw ArgumentError('Thresholds must be greater than 0.');
    }
    if (high > 100) {
      throw ArgumentError('High threshold must be ≤ 100.');
    }
    if (high <= medium) {
      throw ArgumentError(
        'High threshold ($high) must be greater than medium threshold ($medium).',
      );
    }
  }

  /// Returns the hex color string for the given coverage [percent].
  ///
  /// - Green ([_greenColor]) when [percent] ≥ [high]
  /// - Orange ([_orangeColor]) when [percent] ≥ [medium]
  /// - Red ([_redColor]) otherwise
  String colorFor(double percent) {
    if (percent >= high) return _greenColor;
    if (percent >= medium) return _orangeColor;
    return _redColor;
  }
}
