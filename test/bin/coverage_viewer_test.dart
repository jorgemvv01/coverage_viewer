import 'dart:io';
import 'package:test/test.dart';

void main() {
  group('CLI executable', () {
    final executablePath = 'bin/coverage_viewer.dart';

    /// Starts the CLI and waits until it prints the URL it serves on.
    /// The process is killed when the test ends.
    Future<(Process, String)> startServing(List<String> args) async {
      final process = await Process.start(
          'dart', ['run', executablePath, ...args, '--no-open']);
      addTearDown(process.kill);
      process.stderr.drain<void>();
      final output = StringBuffer();
      await process.stdout
          .transform(SystemEncoding().decoder)
          .map((chunk) => (output..write(chunk)).toString())
          .firstWhere((text) => text.contains('Serving report on'))
          .timeout(const Duration(seconds: 30));
      return (process, output.toString());
    }

    Future<String> runUntilServing(List<String> args) async {
      final (process, output) = await startServing(args);
      process.kill();
      return output;
    }

    int servedPort(String output) =>
        int.parse(RegExp(r'Serving report on http://localhost:(\d+)')
            .firstMatch(output)!
            .group(1)!);

    Future<int> freePort() async {
      final socket = await ServerSocket.bind('localhost', 0);
      final port = socket.port;
      await socket.close();
      return port;
    }

    Future<File> writeLcov(String content) async {
      final dir = await Directory.systemTemp.createTemp('coverage_test_');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/test.lcov');
      await file.writeAsString(content);
      return file;
    }

    const oneFile = 'SF:lib/test.dart\nDA:1,1\nLF:1\nLH:1\nend_of_record\n';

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
      final lcov = await writeLcov(oneFile);
      final output =
          await runUntilServing(['--input', lcov.path, '--port', '0']);
      expect(output, contains('Reading coverage from: ${lcov.path}'));
      expect(output, contains('Total files: 1'));
    });

    test('should accept custom port', () async {
      final lcov = await writeLcov(oneFile);
      final port = await freePort();
      final output = await runUntilServing(['-i', lcov.path, '-p', '$port']);
      expect(servedPort(output), port);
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
      final lcov = await writeLcov(oneFile);
      final output = await runUntilServing(['-i', lcov.path, '-p', '0']);
      expect(output, contains('Reading coverage from: ${lcov.path}'));
      expect(servedPort(output), greaterThan(0));
    });

    test('should use default values when no arguments provided', () async {
      final coverageDir = Directory('coverage');
      final defaultFile = File('coverage/lcov.info');
      final createdDir = !await coverageDir.exists();
      final createdFile = !await defaultFile.exists();
      if (createdDir) await coverageDir.create();
      if (createdFile) await defaultFile.writeAsString(oneFile);
      addTearDown(() async {
        if (createdFile) await defaultFile.delete();
        if (createdDir) await coverageDir.delete();
      });

      final output = await runUntilServing(['--port', '0']);
      expect(output, contains('Reading coverage from: coverage/lcov.info'));
    });

    test('should display total files count', () async {
      final lcov = await writeLcov([
        for (final name in ['file1', 'file2', 'file3'])
          'SF:lib/$name.dart\nDA:1,1\nLF:1\nLH:1\nend_of_record',
      ].join('\n'));
      final output = await runUntilServing(['-i', lcov.path, '-p', '0']);
      expect(output, contains('Total files: 3'));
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

    group('output', () {
      late Directory out;

      setUp(() async {
        out = await Directory.systemTemp.createTemp('coverage_out_');
        addTearDown(() => out.delete(recursive: true));
      });

      test('exports static HTML and exits without serving', () async {
        final lcov = await writeLcov(oneFile);
        final dir = '${out.path}/report';
        final result = await Process.run(
            'dart', ['run', executablePath, '-i', lcov.path, '-o', dir]);

        expect(result.exitCode, 0);
        expect(result.stdout.toString(), contains('Report written to'));
        expect(result.stdout.toString(), isNot(contains('Serving report')));
        expect(File('$dir/index.html').existsSync(), isTrue);
        expect(File('$dir/files/lib_test.dart.html').existsSync(), isTrue);
      });

      test('still writes the report when --fail-under fails', () async {
        final lcov = await writeLcov(
            'SF:lib/a.dart\nDA:1,1\nDA:2,0\nLF:2\nLH:1\nend_of_record\n');
        final dir = '${out.path}/report';
        final result = await Process.run('dart', [
          'run',
          executablePath,
          '-i',
          lcov.path,
          '--output',
          dir,
          '--fail-under',
          '80',
        ]);

        expect(result.exitCode, 1);
        expect(result.stdout.toString(), contains('FAILED'));
        expect(File('$dir/index.html').existsSync(), isTrue);
      });

      test('refuses a non-empty directory it did not create', () async {
        final lcov = await writeLcov(oneFile);
        await File('${out.path}/keep.txt').writeAsString('mine');

        final result = await Process.run(
            'dart', ['run', executablePath, '-i', lcov.path, '-o', out.path]);

        expect(result.exitCode, 1);
        expect(result.stdout.toString(),
            contains('Error: Output directory is not empty'));
        expect(File('${out.path}/keep.txt').readAsStringSync(), 'mine');
      });
    });

    group('github-actions', () {
      late Directory dir;
      late File summary;
      late File outputs;

      setUp(() async {
        dir = await Directory.systemTemp.createTemp('coverage_gha_');
        addTearDown(() => dir.delete(recursive: true));
        summary = File('${dir.path}/summary.md');
        outputs = File('${dir.path}/outputs.txt');
        await summary.writeAsString('previous step\n');
      });

      Future<ProcessResult> run(List<String> args, {bool withEnv = true}) =>
          Process.run(
            'dart',
            ['run', executablePath, ...args, '--github-actions', '--no-serve'],
            environment: withEnv
                ? {
                    'GITHUB_STEP_SUMMARY': summary.path,
                    'GITHUB_OUTPUT': outputs.path,
                  }
                : {'GITHUB_STEP_SUMMARY': '', 'GITHUB_OUTPUT': ''},
          );

      test('appends a summary and writes outputs', () async {
        final lcov = await writeLcov(
            'SF:lib/a.dart\nDA:1,1\nDA:2,0\nLF:2\nLH:1\nend_of_record\n');
        final result = await run(['-i', lcov.path, '--fail-under', '40']);

        expect(result.exitCode, 0, reason: '${result.stdout}');
        final md = summary.readAsStringSync();
        expect(md, startsWith('previous step\n'), reason: 'appends');
        expect(md, contains('## Coverage: 50.00%'));
        expect(md, contains('✅ Passed'));
        final out = outputs.readAsStringSync();
        expect(out, contains('coverage=50.00\n'));
        expect(out, contains('passed=true\n'));
        expect(out, contains('report=\n'));
      });

      test('annotates and reports the export when below the minimum', () async {
        final lcov = await writeLcov(
            'SF:lib/a.dart\nDA:1,1\nDA:2,0\nLF:2\nLH:1\nend_of_record\n');
        final html = '${dir.path}/html';
        final result =
            await run(['-i', lcov.path, '--fail-under', '80', '-o', html]);

        expect(result.exitCode, 1);
        expect(
            result.stdout.toString(),
            contains('::error title=Coverage below minimum::Coverage 50.00% '
                'is below the minimum of 80%'));
        final out = outputs.readAsStringSync();
        expect(out, contains('passed=false\n'));
        expect(out, contains('index.html'));
        expect(summary.readAsStringSync(), contains('❌ Below minimum'));
      });

      test('warns instead of failing outside GitHub Actions', () async {
        final lcov = await writeLcov(oneFile);
        final result = await run(['-i', lcov.path], withEnv: false);

        expect(result.exitCode, 0);
        expect(result.stdout.toString(),
            contains('GITHUB_STEP_SUMMARY is not set'));
        expect(result.stdout.toString(), contains('GITHUB_OUTPUT is not set'));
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
      addTearDown(blocker.close);
      final lcov = await writeLcov(oneFile);

      final output =
          await runUntilServing(['-i', lcov.path, '-p', '${blocker.port}']);

      expect(output, contains('Port ${blocker.port} is busy'));
      expect(servedPort(output), isNot(blocker.port));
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

    test('should apply custom threshold options to the report', () async {
      // 65% coverage: orange with the defaults (60/80), red with --medium 70.
      final lcov = await writeLcov([
        'SF:lib/a.dart',
        for (var i = 1; i <= 20; i++) 'DA:$i,${i <= 13 ? 1 : 0}',
        'LF:20',
        'LH:13',
        'end_of_record',
      ].join('\n'));

      final (_, output) = await startServing(
          ['-i', lcov.path, '-p', '0', '--high', '90', '--medium', '70']);

      final client = HttpClient();
      addTearDown(client.close);
      final response = await (await client
              .getUrl(Uri.parse('http://localhost:${servedPort(output)}/')))
          .close();
      final html = await response.transform(SystemEncoding().decoder).join();
      expect(html, contains('65.0%'));
      expect(html, contains('background-color: #e74c3c'),
          reason: 'red with --medium 70');
      expect(html, isNot(contains('background-color: #f39c12')));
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
