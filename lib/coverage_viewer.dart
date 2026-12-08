/// A tool to visualize Dart and Flutter test coverage reports.
///
/// Parses LCOV files and serves an interactive HTML report with
/// color-coded coverage indicators and hierarchical folder navigation.
library coverage_viewer;

export 'src/coverage_viewer.dart' hide isAddressInUse;
export 'src/models/coverage_filter.dart';
export 'src/models/coverage_report.dart';
export 'src/models/coverage_thresholds.dart';
