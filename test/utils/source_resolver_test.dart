import 'dart:io';

import 'package:coverage_viewer/src/utils/source_resolver.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory root;
  late File source;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('resolver_test_');
    source = File(p.join(root.path, 'lib', 'src', 'foo.dart'));
    await source.create(recursive: true);
    await source.writeAsString('void foo() {}');
  });

  tearDown(() => root.delete(recursive: true));

  group('SourceResolver', () {
    test('resolves a relative path against root', () {
      final resolver = SourceResolver(root: root.path);
      expect(resolver.resolve('lib/src/foo.dart')?.path, source.path);
    });

    test('resolves Windows-style separators', () {
      final resolver = SourceResolver(root: root.path);
      expect(resolver.resolve(r'lib\src\foo.dart')?.readAsStringSync(),
          'void foo() {}');
    });

    test('uses an absolute path as is when it exists', () {
      final resolver = SourceResolver(root: '/does/not/matter');
      expect(resolver.resolve(source.path)?.path, source.path);
    });

    test('maps an absolute path from another machine onto root', () {
      final resolver = SourceResolver(root: root.path);
      final file =
          resolver.resolve('/home/runner/work/app/app/lib/src/foo.dart');
      expect(file?.path, source.path);
    });

    test('maps a monorepo-relative path onto a package root', () {
      final resolver = SourceResolver(root: root.path);
      expect(resolver.resolve('packages/core/lib/src/foo.dart')?.path,
          source.path);
    });

    test('returns null when nothing matches', () {
      final resolver = SourceResolver(root: root.path);
      expect(resolver.resolve('lib/missing.dart'), isNull);
    });

    test('defaults root to the current directory', () {
      expect(SourceResolver().root, Directory.current.path);
    });
  });
}
