import 'dart:io';

import 'package:coverage_viewer/coverage_viewer.dart';
import 'package:coverage_viewer/src/export/static_exporter.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

FileReport _file(String path, {Map<int, int> hits = const {1: 1}}) =>
    FileReport(
      path: path,
      lineHits: hits,
      totalLines: hits.length,
      coveredLines: hits.values.where((h) => h > 0).length,
    );

void main() {
  late Directory temp;
  late String out;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('export_test_');
    out = p.join(temp.path, 'report');
  });

  tearDown(() => temp.delete(recursive: true));

  group('StaticExporter.export', () {
    test('writes an index and one page per file with relative links', () async {
      final source = File(p.join(temp.path, 'lib', 'a.dart'));
      await source.create(recursive: true);
      await source.writeAsString('void a() {}\nvoid b() {}\n');
      final report = CoverageReport([
        _file('lib/a.dart', hits: {1: 3, 2: 0}),
        _file('lib/src/b.dart'),
      ]);

      final index =
          await StaticExporter(sourceRoot: temp.path).export(report, out);

      expect(index.path, p.join(out, 'index.html'));
      final indexHtml = await index.readAsString();
      expect(indexHtml, contains('href="files/lib_a.dart.html"'));
      expect(indexHtml, contains('href="files/lib_src_b.dart.html"'));
      expect(indexHtml, isNot(contains('href="/file/')));

      final page = File(p.join(out, 'files', 'lib_a.dart.html'));
      final pageHtml = await page.readAsString();
      expect(pageHtml, contains('void a() {}'));
      expect(pageHtml, contains('line-not-covered'));
      expect(pageHtml, contains('href="../index.html"'));
      expect(File(p.join(out, 'files', 'lib_src_b.dart.html')).existsSync(),
          isTrue);
    });

    test('creates nested output directories', () async {
      final nested = p.join(out, 'deep', 'er');
      await StaticExporter()
          .export(CoverageReport([_file('lib/a.dart')]), nested);
      expect(File(p.join(nested, 'index.html')).existsSync(), isTrue);
    });

    test('refuses a non-empty directory it did not create', () async {
      await Directory(out).create();
      final own = File(p.join(out, 'notes.txt'));
      await own.writeAsString('mine');

      expect(
        () =>
            StaticExporter().export(CoverageReport([_file('lib/a.dart')]), out),
        throwsA(isA<FileSystemException>()),
      );
      expect(await own.readAsString(), 'mine');
      expect(File(p.join(out, 'index.html')).existsSync(), isFalse);
    });

    test('accepts an existing empty directory', () async {
      await Directory(out).create();
      await StaticExporter().export(CoverageReport([_file('lib/a.dart')]), out);
      expect(File(p.join(out, 'index.html')).existsSync(), isTrue);
    });

    test('regenerates a previous export and drops stale pages', () async {
      final exporter = StaticExporter();
      await exporter.export(
          CoverageReport([_file('lib/old.dart'), _file('lib/a.dart')]), out);
      expect(
          File(p.join(out, 'files', 'lib_old.dart.html')).existsSync(), isTrue);

      await exporter.export(CoverageReport([_file('lib/a.dart')]), out);

      expect(File(p.join(out, 'files', 'lib_old.dart.html')).existsSync(),
          isFalse);
      expect(
          File(p.join(out, 'files', 'lib_a.dart.html')).existsSync(), isTrue);
    });

    test('works through CoverageViewer.exportHtml with thresholds', () async {
      final index = await CoverageViewer().exportHtml(
        CoverageReport([
          _file('lib/a.dart', hits: {1: 1, 2: 1, 3: 1, 4: 0}),
        ]),
        out,
        thresholds: CoverageThresholds(high: 90, medium: 80),
      );
      // 75% is red with medium = 80.
      expect(await index.readAsString(), contains('background-color: #e74c3c'));
    });
  });

  group('StaticExporter.pageNames', () {
    test('turns paths into safe, readable names', () {
      final a = _file('lib/src/a.dart');
      final b = _file('/home/runner/work/app/lib/b c.dart');
      final c = _file(r'C:\src\app\lib\c.dart');
      final names = StaticExporter.pageNames([a, b, c]);
      expect(names[a], 'lib_src_a.dart.html');
      expect(names[b], 'home_runner_work_app_lib_b_c.dart.html');
      expect(names[c], 'src_app_lib_c.dart.html');
    });

    test('adds a suffix when names collide, ignoring case', () {
      final files = [
        _file('lib/a_b.dart'),
        _file('lib/a/b.dart'),
        _file('lib/A/B.dart'),
      ];
      final names = StaticExporter.pageNames(files).values.toList();
      expect(names, [
        'lib_a_b.dart.html',
        'lib_a_b.dart-2.html',
        'lib_A_B.dart-3.html',
      ]);
    });

    test('keeps names short enough for file systems', () {
      final long = _file('lib/${'very_long_folder_name/' * 20}a.dart');
      final name = StaticExporter.pageNames([long])[long]!;
      expect(name.length, lessThanOrEqualTo(160));
      expect(name, endsWith('a.dart.html'));
    });
  });
}
