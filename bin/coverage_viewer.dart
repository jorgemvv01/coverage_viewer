import 'dart:io';
import 'package:args/args.dart';
import 'package:coverage_viewer/coverage_viewer.dart';

void main(List<String> arguments) async {
  final parser = ArgParser()
    ..addOption('input',
        abbr: 'i',
        defaultsTo: 'coverage/lcov.info',
        help: 'Path to lcov.info file')
    ..addOption('root',
        abbr: 'r',
        help: 'Project directory used to find the source files listed in '
            'the LCOV file (defaults to the current directory)')
    ..addMultiOption('exclude',
        abbr: 'e',
        splitCommas: false,
        help: 'Glob of files to leave out of the report. Repeat it for '
            'several patterns, e.g. -e "lib/legacy/**" -e "**/*.part.dart"')
    ..addFlag('default-excludes',
        defaultsTo: true,
        help: 'Exclude generated code: *.g.dart, *.freezed.dart, '
            '*.mocks.dart, *.gr.dart, *.config.dart, protobuf, '
            'plugin registrants and gen-l10n files')
    ..addOption('port',
        abbr: 'p', defaultsTo: '8080', help: 'Port for the web server')
    ..addOption('high',
        defaultsTo: '80', help: 'Minimum coverage % for green (high) threshold')
    ..addOption('medium',
        defaultsTo: '60',
        help: 'Minimum coverage % for orange (medium) threshold')
    ..addFlag('open',
        defaultsTo: true,
        help: 'Open the report in the default browser '
            '(use --no-open on CI or remote machines)')
    ..addFlag('help', abbr: 'h', negatable: false, help: 'Show usage');

  try {
    final results = parser.parse(arguments);

    if (results['help'] as bool) {
      print('Coverage viewer');
      print('Usage: coverage_viewer [options]');
      print(parser.usage);
      return;
    }

    final inputPath = results['input'] as String;
    final port = int.parse(results['port'] as String);
    final high = double.parse(results['high'] as String);
    final medium = double.parse(results['medium'] as String);

    late final CoverageThresholds thresholds;
    try {
      thresholds = CoverageThresholds(high: high, medium: medium);
    } on ArgumentError catch (e) {
      print('Error: ${e.message}');
      exit(1);
    }

    final rootPath = results['root'] as String?;
    if (rootPath != null && !Directory(rootPath).existsSync()) {
      print('Error: Root directory not found: $rootPath');
      exit(1);
    }

    final file = File(inputPath);
    if (!file.existsSync()) {
      print('Error: File not found: $inputPath');
      print('Please run: flutter test --coverage');
      exit(1);
    }

    print('Reading coverage from: $inputPath');
    final content = await file.readAsString();

    final viewer = CoverageViewer();
    final CoverageFilter filter;
    try {
      filter = CoverageFilter(
        exclude: results['exclude'] as List<String>,
        useDefaults: results['default-excludes'] as bool,
      );
    } on FormatException catch (e) {
      print('Error: Invalid --exclude pattern: ${e.message}');
      exit(1);
    }
    final fullReport = viewer.parseLcov(content);
    final report = filter.apply(fullReport);

    final excludedCount = fullReport.files.length - report.files.length;
    if (excludedCount > 0) {
      print('Excluded files: $excludedCount');
    }
    print('Total files: ${report.files.length}');

    late HttpServer server;

    ProcessSignal.sigint.watch().listen((signal) async {
      print('\n\nShutting down gracefully...');
      await server.close(force: false);
      print('Server closed. Goodbye!');
      exit(0);
    });

    if (!Platform.isWindows) {
      ProcessSignal.sigterm.watch().listen((signal) async {
        print('\n\nShutting down gracefully...');
        await server.close(force: false);
        print('Server closed. Goodbye!');
        exit(0);
      });
    }

    server = await viewer.startServer(
      report,
      port,
      thresholds: thresholds,
      sourceRoot: rootPath,
      openBrowser: results['open'] as bool,
    );
    if (port != 0 && server.port != port) {
      print('Port $port is busy, using ${server.port} instead');
    }
    print('Serving report on http://localhost:${server.port}');
    print('Press Ctrl+C to stop');
  } catch (e) {
    print('Error: $e');
    exit(1);
  }
}
