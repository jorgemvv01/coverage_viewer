import 'package:coverage_viewer/coverage_viewer.dart';
import 'package:coverage_viewer/src/reporting/github_actions_reporter.dart';
import 'package:test/test.dart';

FileReport _file(String path, int covered, int total) => FileReport(
      path: path,
      lineHits: {},
      totalLines: total,
      coveredLines: covered,
    );

void main() {
  final reporter = GitHubActionsReporter(worstFilesCount: 2);
  final report = CoverageReport([
    _file('lib/full.dart', 10, 10),
    _file('lib/half.dart', 5, 10),
    _file('lib/low.dart', 1, 10),
    _file('lib/mid.dart', 8, 10),
    _file('lib/empty.dart', 0, 0),
  ]);
  // 24 / 40 = 60%.

  group('summaryMarkdown', () {
    test('shows totals, minimum and result', () {
      final md = reporter.summaryMarkdown(report, minimum: 80);
      expect(md, contains('## Coverage: 60.00%'));
      expect(md, contains('| 24 / 40 | 5 | 80% | ❌ Below minimum |'));
    });

    test('shows a passing result', () {
      final md = reporter.summaryMarkdown(report, minimum: 60);
      expect(md, contains('✅ Passed'));
    });

    test('shows dashes without a minimum', () {
      final md = reporter.summaryMarkdown(report);
      expect(md, contains('| 24 / 40 | 5 | - | - |'));
    });

    test('lists the least covered files, worst first, up to the limit', () {
      final md = reporter.summaryMarkdown(report);
      expect(md, contains('Least covered files'));
      final low = md.indexOf('`lib/low.dart` | 10.00% | 1 / 10');
      final half = md.indexOf('`lib/half.dart` | 50.00% | 5 / 10');
      expect(low, isNonNegative);
      expect(half, greaterThan(low));
      expect(md, isNot(contains('lib/mid.dart')), reason: 'limit is 2');
      expect(md, isNot(contains('lib/empty.dart')), reason: 'no lines');
    });

    test('skips the file list when everything is covered', () {
      final md =
          reporter.summaryMarkdown(CoverageReport([_file('lib/a.dart', 3, 3)]));
      expect(md, isNot(contains('Least covered files')));
    });

    test('escapes table characters in paths', () {
      final md = reporter
          .summaryMarkdown(CoverageReport([_file('lib/a|b`c.dart', 0, 1)]));
      expect(md, contains(r"`lib/a\|b'c.dart`"));
    });

    test('mentions the HTML report path', () {
      final md = reporter.summaryMarkdown(report, reportPath: 'out/index.html');
      expect(md, contains('`out/index.html`'));
    });
  });

  group('outputs', () {
    test('reports values and pass/fail', () {
      expect(
          reporter.outputs(report, minimum: 80, reportPath: 'r/index.html'), {
        'coverage': '60.00',
        'covered-lines': '24',
        'total-lines': '40',
        'files': '5',
        'passed': 'false',
        'report': 'r/index.html',
      });
      expect(reporter.outputs(report)['passed'], 'true');
      expect(reporter.outputs(report)['report'], '');
    });

    test('writes one key=value line per output without newlines', () {
      final content =
          reporter.outputsFileContent({'a': '1', 'b': 'x\ny', 'c': ''});
      expect(content, 'a=1\nb=x y\nc=\n');
    });
  });

  group('failureAnnotation', () {
    test('is an error workflow command when below the minimum', () {
      expect(
        reporter.failureAnnotation(report, 75.5),
        '::error title=Coverage below minimum::Coverage 60.00% is below '
        'the minimum of 75.5%',
      );
    });

    test('is null when the minimum is met or not set', () {
      expect(reporter.failureAnnotation(report, 60), isNull);
      expect(reporter.failureAnnotation(report, null), isNull);
    });
  });
}
