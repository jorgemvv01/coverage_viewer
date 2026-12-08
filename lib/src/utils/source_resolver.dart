import 'dart:io';

import 'package:path/path.dart' as p;

/// Finds the source file on disk for a path reported in an LCOV file.
///
/// LCOV paths can be relative to the project (`lib/foo.dart`) or absolute
/// paths from the machine that ran the tests, such as a CI runner
/// (`/home/runner/work/app/app/lib/foo.dart`). The resolver tries, in order:
///
/// 1. the path as is, if it is absolute and exists;
/// 2. the path joined to [root];
/// 3. ever shorter trailing parts of the path joined to [root], so a CI path
///    still finds `root/lib/foo.dart`.
class SourceResolver {
  /// Directory that relative LCOV paths are resolved against.
  final String root;

  /// Creates a resolver for paths relative to [root] (defaults to the
  /// current directory).
  SourceResolver({String? root}) : root = root ?? Directory.current.path;

  /// Returns the existing file for [lcovPath], or `null` if none is found.
  File? resolve(String lcovPath) {
    final normalized = lcovPath.replaceAll('\\', '/');
    final context = p.Context(style: p.Style.posix);

    if (context.isAbsolute(normalized) || p.isAbsolute(lcovPath)) {
      final direct = File(lcovPath);
      if (direct.existsSync()) return direct;
    } else {
      final joined = File(p.join(root, normalized));
      if (joined.existsSync()) return joined;
    }

    final parts = context.split(normalized).where((s) => s != '/').toList();
    for (var i = 1; i < parts.length; i++) {
      final candidate = File(p.joinAll([root, ...parts.sublist(i)]));
      if (candidate.existsSync()) return candidate;
    }
    return null;
  }
}
