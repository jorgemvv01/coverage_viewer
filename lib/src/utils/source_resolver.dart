import 'dart:io';

import 'package:path/path.dart' as p;

/// A source file found on disk for an LCOV path.
class ResolvedSource {
  /// The file on disk.
  final File file;

  /// True when the file was found only by an anchor directory such as
  /// `lib/`, so it may belong to another package with the same layout.
  final bool approximate;

  /// Creates a [ResolvedSource].
  const ResolvedSource(this.file, {this.approximate = false});
}

/// Finds the source file on disk for a path reported in an LCOV file.
///
/// LCOV paths can be relative to the project (`lib/foo.dart`) or absolute
/// paths from the machine that ran the tests, such as a CI runner
/// (`/home/runner/work/app/app/lib/foo.dart`). The resolver tries, in order:
///
/// 1. the path as is, if it is absolute and exists;
/// 2. a relative path joined to [root];
/// 3. the part of the path after the last segment named like [root]'s
///    directory (`.../app/lib/foo.dart` with root `app`);
/// 4. for absolute paths only, the part starting at an anchor directory
///    (`lib`, `bin`, `test`, ...). This match is marked
///    [ResolvedSource.approximate].
///
/// It never matches on a bare file name, so a file is not mistaken for
/// another one with the same name.
class SourceResolver {
  /// Top-level directories of a Dart package, used as anchors in step 4.
  static const anchors = {
    'lib',
    'bin',
    'test',
    'integration_test',
    'example',
    'tool',
  };

  /// Directory that relative LCOV paths are resolved against.
  final String root;

  /// Creates a resolver for paths relative to [root] (defaults to the
  /// current directory).
  SourceResolver({String? root}) : root = root ?? Directory.current.path;

  /// Returns the source for [lcovPath], or `null` if none is found.
  ResolvedSource? resolve(String lcovPath) {
    final context = p.Context(style: p.Style.posix);
    final normalized = lcovPath.replaceAll('\\', '/');
    final parts = context.split(normalized).where((s) => s != '/').toList();
    final isAbsolute = context.isAbsolute(normalized) ||
        p.isAbsolute(lcovPath) ||
        (parts.isNotEmpty && RegExp(r'^[A-Za-z]:$').hasMatch(parts.first));

    File? existing(Iterable<String> segments) {
      // Join segment by segment so the result uses the platform separator.
      final file = File(p.joinAll([root, ...segments]));
      return file.existsSync() ? file : null;
    }

    if (isAbsolute) {
      final direct = File(lcovPath);
      if (direct.existsSync()) return ResolvedSource(direct);
    } else {
      final joined = existing(parts);
      if (joined != null) return ResolvedSource(joined);
    }

    final rootName = p.basename(p.normalize(p.absolute(root)));
    final rootIndex = parts.lastIndexOf(rootName);
    if (rootIndex != -1 && rootIndex < parts.length - 1) {
      final found = existing(parts.sublist(rootIndex + 1));
      if (found != null) return ResolvedSource(found);
    }

    if (isAbsolute) {
      for (var i = 0; i < parts.length - 1; i++) {
        if (!anchors.contains(parts[i])) continue;
        final found = existing(parts.sublist(i));
        if (found != null) return ResolvedSource(found, approximate: true);
      }
    }
    return null;
  }
}
