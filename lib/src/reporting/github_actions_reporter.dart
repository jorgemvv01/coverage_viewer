import '../models/coverage_report.dart';
import '../utils/percent_formatter.dart';

/// Builds what the GitHub Actions integration writes: a markdown job
/// summary, step outputs and an error annotation.
class GitHubActionsReporter {
  /// How many of the least covered files the summary lists.
  final int worstFilesCount;

  GitHubActionsReporter({this.worstFilesCount = 10});

  /// Markdown for `$GITHUB_STEP_SUMMARY`.
  String summaryMarkdown(
    CoverageReport report, {
    double? minimum,
    String? reportPath,
  }) {
    final percent = formatPercent(report.coveredLines, report.totalLines);
    final buffer = StringBuffer()
      ..writeln('## Coverage: $percent%')
      ..writeln()
      ..writeln('| Lines covered | Files | Minimum | Result |')
      ..writeln('|---|---|---|---|')
      ..writeln('| ${report.coveredLines} / ${report.totalLines} '
          '| ${report.files.length} '
          '| ${minimum == null ? '-' : '${formatMinimum(minimum)}%'} '
          '| ${_result(report, minimum)} |')
      ..writeln();

    final worst = report.files.where((f) => f.totalLines > 0).toList()
      ..sort((a, b) {
        final byPercent = a.coveragePercent.compareTo(b.coveragePercent);
        return byPercent != 0 ? byPercent : a.path.compareTo(b.path);
      });
    final shown = worst.take(worstFilesCount).toList();
    if (shown.isNotEmpty && shown.first.coveredLines < shown.first.totalLines) {
      buffer
        ..writeln('<details><summary>Least covered files</summary>')
        ..writeln()
        ..writeln('| File | Coverage | Lines |')
        ..writeln('|---|---|---|');
      for (final file in shown) {
        if (file.coveredLines == file.totalLines) break;
        buffer.writeln('| `${_escapeCell(file.path)}` '
            '| ${formatPercent(file.coveredLines, file.totalLines)}% '
            '| ${file.coveredLines} / ${file.totalLines} |');
      }
      buffer
        ..writeln()
        ..writeln('</details>')
        ..writeln();
    }

    if (reportPath != null) {
      buffer
        ..writeln('HTML report written to `${_escapeCell(reportPath)}`.')
        ..writeln();
    }
    return buffer.toString();
  }

  /// Key/value pairs for `$GITHUB_OUTPUT`.
  Map<String, String> outputs(
    CoverageReport report, {
    double? minimum,
    String? reportPath,
  }) {
    return {
      'coverage': formatPercent(report.coveredLines, report.totalLines),
      'covered-lines': '${report.coveredLines}',
      'total-lines': '${report.totalLines}',
      'files': '${report.files.length}',
      'passed': '${minimum == null || report.meetsMinimum(minimum)}',
      'report': reportPath ?? '',
    };
  }

  /// The `$GITHUB_OUTPUT` file content for [outputs] (one `key=value` per
  /// line, values never contain newlines).
  String outputsFileContent(Map<String, String> outputs) => outputs.entries
      .map((e) => '${e.key}=${e.value.replaceAll(RegExp(r'[\r\n]'), ' ')}\n')
      .join();

  /// A workflow command that shows an error annotation on the run and PR,
  /// or `null` when coverage meets [minimum].
  String? failureAnnotation(CoverageReport report, double? minimum) {
    if (minimum == null || report.meetsMinimum(minimum)) return null;
    final percent = formatPercent(report.coveredLines, report.totalLines);
    return '::error title=Coverage below minimum::Coverage $percent% is '
        'below the minimum of ${formatMinimum(minimum)}%';
  }

  String _result(CoverageReport report, double? minimum) {
    if (minimum == null) return '-';
    return report.meetsMinimum(minimum) ? '✅ Passed' : '❌ Below minimum';
  }

  String _escapeCell(String text) =>
      text.replaceAll('|', r'\|').replaceAll('`', "'");
}
