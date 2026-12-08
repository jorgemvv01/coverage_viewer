import 'dart:io';
import 'package:test/test.dart';

void main() {
  group('CLI executable', () {
    final executablePath = 'bin/coverage_viewer.dart';

    test('should show help when --help flag is provided', () async {
      final result = await Process.run(
        'dart',
        ['run', executablePath, '--help'],
      );

      expect(result.exitCode, 0);
      expect(result.stdout.toString(), contains('Coverage viewer'));
      expect(result.stdout.toString(), contains('Usage:'));
      expect(result.stdout.toString(), contains('--input'));
      expect(result.stdout.toString(), contains('--port'));
    });

    test('should show help when -h flag is provided', () async {
      final result = await Process.run(
        'dart',
        ['run', executablePath, '-h'],
      );

      expect(result.exitCode, 0);
      expect(result.stdout.toString(), contains('Coverage viewer'));
    });

    test('should show error when lcov file does not exist', () async {
      final result = await Process.run(
        'dart',
        ['run', executablePath, '--input', 'non_existent_file.info'],
      );

      expect(result.exitCode, 1);
      expect(result.stdout.toString(), contains('Error: File not found'));
      expect(result.stdout.toString(), contains('non_existent_file.info'));
    });

    test('should accept custom input path', () async {
      final tempDir = await Directory.systemTemp.createTemp('coverage_test_');
      final tempFile = File('${tempDir.path}/test.lcov');
      await tempFile.writeAsString('''
        SF:lib/test.dart
        DA:1,1
        LF:1
        LH:1
        end_of_record
        ''');

      final process = await Process.start(
        'dart',
        [
          'run',
          executablePath,
          '--input',
          tempFile.path,
          '--port',
          '0',
          '--no-open'
        ],
      );

      await Future.delayed(Duration(milliseconds: 500));

      expect(process.pid, greaterThan(0));

      process.kill();
      await tempDir.delete(recursive: true);
    });

    test('should accept custom port', () async {
      final tempDir = await Directory.systemTemp.createTemp('coverage_test_');
      final tempFile = File('${tempDir.path}/test.lcov');
      await tempFile.writeAsString('''
        SF:lib/test.dart
        DA:1,1
        LF:1
        LH:1
        end_of_record
        ''');

      final process = await Process.start(
        'dart',
        ['run', executablePath, '-i', tempFile.path, '-p', '9999', '--no-open'],
      );

      final outputLines = <String>[];
      process.stdout
          .transform(SystemEncoding().decoder)
          .listen((line) => outputLines.add(line));

      await Future.delayed(Duration(seconds: 3));
      final output = outputLines.join('\n');
      expect(output, contains('9999'));

      process.kill();
      await tempDir.delete(recursive: true);
    });

    test('should handle invalid port number', () async {
      final result = await Process.run(
        'dart',
        ['run', executablePath, '--port', 'invalid'],
      );

      expect(result.exitCode, 1);
      expect(result.stdout.toString(), contains('Error'));
    });

    test('should parse arguments correctly with short flags', () async {
      final tempDir = await Directory.systemTemp.createTemp('coverage_test_');
      final tempFile = File('${tempDir.path}/test.lcov');
      await tempFile.writeAsString('''
        SF:lib/test.dart
        DA:1,1
        LF:1
        LH:1
        end_of_record
        ''');

      final process = await Process.start(
        'dart',
        ['run', executablePath, '-i', tempFile.path, '-p', '0', '--no-open'],
      );

      await Future.delayed(Duration(milliseconds: 500));
      expect(process.pid, greaterThan(0));

      process.kill();
      await tempDir.delete(recursive: true);
    });

    test('should use default values when no arguments provided', () async {
      final coverageDir = Directory('coverage');
      final defaultFile = File('coverage/lcov.info');

      var createdDir = false;
      var createdFile = false;

      if (!await coverageDir.exists()) {
        await coverageDir.create();
        createdDir = true;
      }

      if (!await defaultFile.exists()) {
        await defaultFile.writeAsString('''
        SF:lib/test.dart
        DA:1,1
        LF:1
        LH:1
        end_of_record
        ''');
        createdFile = true;
      }

      final process = await Process.start(
        'dart',
        ['run', executablePath, '--port', '0', '--no-open'],
      );

      final outputLines = <String>[];
      process.stdout
          .transform(SystemEncoding().decoder)
          .listen((line) => outputLines.add(line));

      await Future.delayed(Duration(seconds: 3));

      final output = outputLines.join('\n');
      expect(output, contains('Reading coverage from: coverage/lcov.info'));

      process.kill();

      if (createdFile) await defaultFile.delete();
      if (createdDir) await coverageDir.delete();
    });

    test('should display total files count', () async {
      final tempDir = await Directory.systemTemp.createTemp('coverage_test_');
      final tempFile = File('${tempDir.path}/test.lcov');
      await tempFile.writeAsString('''
        SF:lib/file1.dart
        DA:1,1
        LF:1
        LH:1
        end_of_record
        SF:lib/file2.dart
        DA:1,1
        LF:1
        LH:1
        end_of_record
        SF:lib/file3.dart
        DA:1,1
        LF:1
        LH:1
        end_of_record
        ''');

      final process = await Process.start(
        'dart',
        ['run', executablePath, '-i', tempFile.path, '-p', '0', '--no-open'],
      );

      final outputLines = <String>[];
      process.stdout
          .transform(SystemEncoding().decoder)
          .listen((line) => outputLines.add(line));

      await Future.delayed(Duration(seconds: 3));

      final output = outputLines.join('\n');
      expect(output, contains('Total files: 3'));

      process.kill();
      await tempDir.delete(recursive: true);
    });

    test('should show error when root directory does not exist', () async {
      final tempDir = await Directory.systemTemp.createTemp('coverage_test_');
      final tempFile = File('${tempDir.path}/test.lcov');
      await tempFile.writeAsString('SF:lib/a.dart\nDA:1,1\nend_of_record\n');

      final result = await Process.run(
        'dart',
        ['run', executablePath, '-i', tempFile.path, '--root', 'no_such_dir'],
      );

      expect(result.exitCode, 1);
      expect(result.stdout.toString(), contains('Root directory not found'));
      await tempDir.delete(recursive: true);
    });

    Future<String> runUntilServing(List<String> args) async {
      final process = await Process.start(
          'dart', ['run', executablePath, ...args, '--no-open']);
      final output = StringBuffer();
      await process.stdout
          .transform(SystemEncoding().decoder)
          .map((chunk) => (output..write(chunk)).toString())
          .firstWhere((text) => text.contains('Serving report on'))
          .timeout(const Duration(seconds: 20));
      process.kill();
      return output.toString();
    }

    group('excludes', () {
      late Directory tempDir;
      late File lcov;

      setUp(() async {
        tempDir = await Directory.systemTemp.createTemp('coverage_test_');
        lcov = File('${tempDir.path}/test.lcov');
        await lcov.writeAsString([
          for (final path in [
            'lib/a.dart',
            'lib/a.g.dart',
            'lib/a.freezed.dart',
            'lib/legacy/old.dart',
          ])
            'SF:$path\nDA:1,1\nLF:1\nLH:1\nend_of_record',
        ].join('\n'));
      });

      tearDown(() => tempDir.delete(recursive: true));

      test('drops generated files by default', () async {
        final output = await runUntilServing(['-i', lcov.path, '-p', '0']);
        expect(output, contains('Excluded files: 2'));
        expect(output, contains('Total files: 2'));
      });

      test('applies --exclude on top of the defaults', () async {
        final output = await runUntilServing(
            ['-i', lcov.path, '-p', '0', '--exclude', 'lib/legacy/**']);
        expect(output, contains('Excluded files: 3'));
        expect(output, contains('Total files: 1'));
      });

      test('does not split brace patterns on commas', () async {
        final output = await runUntilServing(
            ['-i', lcov.path, '-p', '0', '-e', 'lib/{legacy,other}/**']);
        expect(output, contains('Excluded files: 3'));
      });

      test('keeps everything with --no-default-excludes', () async {
        final output = await runUntilServing(
            ['-i', lcov.path, '-p', '0', '--no-default-excludes']);
        expect(output, isNot(contains('Excluded files')));
        expect(output, contains('Total files: 4'));
      });

      test('rejects an invalid pattern', () async {
        final result = await Process.run('dart',
            ['run', executablePath, '-i', lcov.path, '-e', 'lib/[oops']);
        expect(result.exitCode, 1);
        expect(result.stdout.toString(), contains('Invalid --exclude pattern'));
      });
    });

    group('fail-under', () {
      late Directory tempDir;
      late File lcov;

      setUp(() async {
        tempDir = await Directory.systemTemp.createTemp('coverage_test_');
        lcov = File('${tempDir.path}/test.lcov');
        // 3 of 4 lines covered = 75%.
        await lcov.writeAsString(
            'SF:lib/a.dart\nDA:1,1\nDA:2,1\nDA:3,1\nDA:4,0\nLF:4\nLH:3\n'
            'end_of_record\n');
      });

      tearDown(() => tempDir.delete(recursive: true));

      Future<ProcessResult> run(List<String> args) => Process.run(
          'dart', ['run', executablePath, '-i', lcov.path, ...args]);

      test('fails without serving when coverage is below the minimum',
          () async {
        final result = await run(['--fail-under', '80']);
        expect(result.exitCode, 1);
        expect(result.stdout.toString(), contains('Coverage: 75.00%'));
        expect(result.stdout.toString(),
            contains('FAILED: coverage 75.00% is below the minimum of 80%'));
        expect(result.stdout.toString(), isNot(contains('Serving report')));
      });

      test('passes with --no-serve when coverage meets the minimum', () async {
        final result = await run(['--fail-under', '75', '--no-serve']);
        expect(result.exitCode, 0);
        expect(result.stdout.toString(),
            contains('OK: coverage meets the minimum of 75%'));
      });

      test('accepts decimal minimums', () async {
        final result = await run(['--fail-under', '75.5', '--no-serve']);
        expect(result.exitCode, 1);
        expect(result.stdout.toString(), contains('minimum of 75.5%'));
      });

      test('passes when coverage exactly equals the minimum', () async {
        // 29 of 100 lines: 29 / 100 * 100 is 28.999999999999996 as a double.
        final exact = File('${tempDir.path}/exact.lcov');
        await exact.writeAsString([
          'SF:lib/a.dart',
          for (var i = 1; i <= 100; i++) 'DA:$i,${i <= 29 ? 1 : 0}',
          'LF:100',
          'LH:29',
          'end_of_record',
        ].join('\n'));

        final result = await Process.run('dart', [
          'run',
          executablePath,
          '-i',
          exact.path,
          '--fail-under',
          '29',
          '--no-serve',
        ]);
        expect(result.stdout.toString(), contains('Coverage: 29.00%'));
        expect(result.stdout.toString(), contains('OK: coverage meets'));
        expect(result.exitCode, 0);
      });

      test('rejects values outside 0-100', () async {
        for (final value in ['abc', '-1', '101']) {
          final result = await run(['--fail-under', value, '--no-serve']);
          expect(result.exitCode, 1, reason: value);
          expect(result.stdout.toString(), contains('--fail-under must be'));
        }
      });

      test('--no-serve alone prints the summary and exits 0', () async {
        final result = await run(['--no-serve']);
        expect(result.exitCode, 0);
        expect(result.stdout.toString(), contains('Coverage: 75.00%'));
        expect(result.stdout.toString(), isNot(contains('Serving report')));
      });
    });

    test('should show --open option in help', () async {
      final result = await Process.run(
        'dart',
        ['run', executablePath, '--help'],
      );

      expect(result.stdout.toString(), contains('--[no-]open'));
    });

    test('should fall back to another port when the port is busy', () async {
      final blocker = await ServerSocket.bind('localhost', 0);
      final busyPort = blocker.port;
      final tempDir = await Directory.systemTemp.createTemp('coverage_test_');
      final tempFile = File('${tempDir.path}/test.lcov');
      await tempFile
          .writeAsString('SF:lib/a.dart\nDA:1,1\nLF:1\nLH:1\nend_of_record\n');

      final process = await Process.start(
        'dart',
        [
          'run',
          executablePath,
          '-i',
          tempFile.path,
          '-p',
          '$busyPort',
          '--no-open'
        ],
      );
      final output = StringBuffer();
      final served =
          process.stdout.transform(SystemEncoding().decoder).map((chunk) {
        output.write(chunk);
        return output.toString();
      }).firstWhere((text) => text.contains('Serving report on'));
      await served.timeout(const Duration(seconds: 20));

      expect(output.toString(), contains('Port $busyPort is busy'));
      final match =
          RegExp(r'http://localhost:(\d+)').firstMatch(output.toString());
      expect(match, isNotNull);
      expect(int.parse(match!.group(1)!), isNot(busyPort));

      process.kill();
      await blocker.close();
      await tempDir.delete(recursive: true);
    });

    test('should show --high and --medium options in help', () async {
      final result = await Process.run(
        'dart',
        ['run', executablePath, '--help'],
      );

      expect(result.exitCode, 0);
      expect(result.stdout.toString(), contains('--high'));
      expect(result.stdout.toString(), contains('--medium'));
    });

    test('should accept custom threshold options', () async {
      final tempDir = await Directory.systemTemp.createTemp('coverage_test_');
      final tempFile = File('${tempDir.path}/test.lcov');
      await tempFile.writeAsString('''
        SF:lib/test.dart
        DA:1,1
        LF:1
        LH:1
        end_of_record
        ''');

      final process = await Process.start(
        'dart',
        [
          'run',
          executablePath,
          '-i',
          tempFile.path,
          '-p',
          '0',
          '--high',
          '90',
          '--medium',
          '70',
          '--no-open',
        ],
      );

      await Future.delayed(Duration(milliseconds: 500));
      expect(process.pid, greaterThan(0));

      process.kill();
      await tempDir.delete(recursive: true);
    });

    test('should show error for invalid threshold values', () async {
      final tempDir = await Directory.systemTemp.createTemp('coverage_test_');
      final tempFile = File('${tempDir.path}/test.lcov');
      await tempFile.writeAsString('''
        SF:lib/test.dart
        DA:1,1
        LF:1
        LH:1
        end_of_record
        ''');

      final result = await Process.run(
        'dart',
        [
          'run',
          executablePath,
          '-i',
          tempFile.path,
          '--high',
          '50',
          '--medium',
          '80',
        ],
      );

      expect(result.exitCode, 1);
      expect(result.stdout.toString(), contains('Error'));

      await tempDir.delete(recursive: true);
    });
  });
}
