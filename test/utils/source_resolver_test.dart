import 'dart:io';

import 'package:coverage_viewer/src/utils/source_resolver.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory temp;
  late Directory root;
  late File source;

  Future<File> write(String relative, String content) async {
    final file = File(p.joinAll([temp.path, ...relative.split('/')]));
    await file.create(recursive: true);
    await file.writeAsString(content);
    return file;
  }

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('resolver_test_');
    root = Directory(p.join(temp.path, 'app'));
    source = await write('app/lib/src/foo.dart', 'void foo() {}');
  });

  tearDown(() => temp.delete(recursive: true));

  group('SourceResolver', () {
    test('resolves a relative path against root', () {
      final resolved = SourceResolver(root: root.path).resolve(
        'lib/src/foo.dart',
      );
      expect(resolved?.file.path, source.path);
      expect(resolved?.approximate, isFalse);
    });

    test('resolves Windows-style separators', () {
      final resolved = SourceResolver(root: root.path).resolve(
        r'lib\src\foo.dart',
      );
      expect(resolved?.file.readAsStringSync(), 'void foo() {}');
    });

    test('uses an absolute path as is when it exists', () {
      final resolved = SourceResolver(root: '/does/not/matter').resolve(
        source.path,
      );
      expect(resolved?.file.path, source.path);
      expect(resolved?.approximate, isFalse);
    });

    test('maps a CI path containing the root folder name exactly', () {
      final resolved = SourceResolver(root: root.path).resolve(
        '/home/runner/work/app/app/lib/src/foo.dart',
      );
      expect(resolved?.file.path, source.path);
      expect(resolved?.approximate, isFalse);
    });

    test('maps a monorepo path that names the package folder', () {
      final resolved = SourceResolver(root: root.path).resolve(
        'packages/app/lib/src/foo.dart',
      );
      expect(resolved?.file.path, source.path);
      expect(resolved?.approximate, isFalse);
    });

    test('maps an unknown absolute path by its lib/ anchor, approximately', () {
      final resolved = SourceResolver(root: root.path).resolve(
        '/builds/other_name/lib/src/foo.dart',
      );
      expect(resolved?.file.path, source.path);
      expect(resolved?.approximate, isTrue);
    });

    test('does not map a relative path from another package', () async {
      await write('app/lib/main.dart', 'void main() {}');
      final resolved = SourceResolver(root: root.path).resolve(
        'packages/other/lib/main.dart',
      );
      expect(resolved, isNull);
    });

    test('never matches on a bare file name', () async {
      await write('app/foo.dart', 'wrong file');
      final resolved = SourceResolver(root: root.path).resolve(
        '/somewhere/else/src/foo.dart',
      );
      expect(resolved, isNull);
    });

    test('returns null when nothing matches', () {
      expect(
          SourceResolver(root: root.path).resolve('lib/missing.dart'), isNull);
    });

    test('defaults root to the current directory', () {
      expect(SourceResolver().root, Directory.current.path);
    });
  });
}
