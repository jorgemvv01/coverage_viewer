import 'package:coverage_viewer/coverage_viewer.dart';
import 'package:test/test.dart';

FileReport _file(String path, {int total = 10, int covered = 5}) => FileReport(
      path: path,
      lineHits: {},
      totalLines: total,
      coveredLines: covered,
    );

void main() {
  group('CoverageFilter', () {
    test('excludes Flutter generated files by default', () {
      final filter = CoverageFilter();
      for (final path in [
        'lib/models/user.g.dart',
        'lib/models/user.freezed.dart',
        'test/mocks/api.mocks.dart',
        'lib/router/app_router.gr.dart',
        'lib/di/injection.config.dart',
        'lib/proto/msg.pb.dart',
        'lib/generated_plugin_registrant.dart',
        'lib/l10n/app_localizations_es.dart',
      ]) {
        expect(filter.isExcluded(path), isTrue, reason: path);
      }
    });

    test('keeps regular source files', () {
      final filter = CoverageFilter();
      expect(filter.isExcluded('lib/models/user.dart'), isFalse);
      expect(filter.isExcluded('lib/gadget.dart'), isFalse);
    });

    test('defaults can be turned off', () {
      final filter = CoverageFilter(useDefaults: false);
      expect(filter.isExcluded('lib/models/user.g.dart'), isFalse);
      expect(filter.exclude, isEmpty);
    });

    test('applies custom patterns', () {
      final filter = CoverageFilter(exclude: ['lib/legacy/**', '**/main.dart']);
      expect(filter.isExcluded('lib/legacy/old/thing.dart'), isTrue);
      expect(filter.isExcluded('lib/main.dart'), isTrue);
      expect(filter.isExcluded('lib/modern/thing.dart'), isFalse);
    });

    test('supports brace alternatives', () {
      final filter =
          CoverageFilter(exclude: ['lib/{ui,widgets}/**'], useDefaults: false);
      expect(filter.isExcluded('lib/ui/a.dart'), isTrue);
      expect(filter.isExcluded('lib/widgets/b.dart'), isTrue);
      expect(filter.isExcluded('lib/core/c.dart'), isFalse);
    });

    test('matches absolute paths from another machine', () {
      final filter = CoverageFilter(exclude: ['lib/legacy/**']);
      expect(filter.isExcluded('/home/runner/work/app/app/lib/legacy/x.dart'),
          isTrue);
      expect(filter.isExcluded('/home/runner/work/app/app/lib/user.g.dart'),
          isTrue);
    });

    test('matches absolute patterns against absolute paths', () {
      final filter = CoverageFilter(
          exclude: ['/home/me/app/lib/legacy/**'], useDefaults: false);
      expect(filter.isExcluded('/home/me/app/lib/legacy/x.dart'), isTrue);
      expect(filter.isExcluded('/home/me/app/lib/core/x.dart'), isFalse);
      expect(filter.isExcluded('/other/app/lib/legacy/x.dart'), isFalse);
    });

    test('matches absolute Windows patterns', () {
      final filter = CoverageFilter(
          exclude: [r'C:\src\app\lib\legacy\**'], useDefaults: false);
      expect(filter.isExcluded(r'C:\src\app\lib\legacy\x.dart'), isTrue);
    });

    test('ignores a leading ./ in patterns', () {
      final filter =
          CoverageFilter(exclude: ['./lib/legacy/**'], useDefaults: false);
      expect(filter.isExcluded('lib/legacy/x.dart'), isTrue);
      expect(filter.isExcluded('/ci/app/lib/legacy/x.dart'), isTrue);
    });

    test('matches Windows paths', () {
      final filter = CoverageFilter(exclude: ['lib/legacy/**']);
      expect(filter.isExcluded(r'C:\src\app\lib\legacy\x.dart'), isTrue);
      expect(filter.isExcluded(r'lib\models\user.g.dart'), isTrue);
    });

    test('apply returns a report without excluded files and new totals', () {
      final report = CoverageReport([
        _file('lib/a.dart', total: 10, covered: 10),
        _file('lib/a.g.dart', total: 90, covered: 0),
      ]);

      final filtered = CoverageFilter().apply(report);

      expect(filtered.files.map((f) => f.path), ['lib/a.dart']);
      expect(filtered.coveragePercent, 100);
      expect(report.files, hasLength(2), reason: 'original is untouched');
    });

    test('exposes the effective patterns', () {
      final filter = CoverageFilter(exclude: ['lib/x/**']);
      expect(filter.exclude, containsAll(CoverageFilter.defaultExcludes));
      expect(filter.exclude.last, 'lib/x/**');
    });

    test('throws on an invalid glob', () {
      expect(
          () => CoverageFilter(exclude: ['lib/[oops']), throwsFormatException);
    });
  });
}
