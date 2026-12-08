/// An aggregated coverage report parsed from an LCOV file.
///
/// Contains a list of [FileReport] entries and provides computed
/// totals, percentage, folder grouping, and a hierarchical tree view.
class CoverageReport {
  /// The individual file reports that make up this coverage report.
  final List<FileReport> files;

  /// Creates a [CoverageReport] from the given [files].
  CoverageReport(this.files);

  /// Total number of tracked lines across all files.
  int get totalLines => files.fold(0, (sum, f) => sum + f.totalLines);

  /// Total number of covered (hit) lines across all files.
  int get coveredLines => files.fold(0, (sum, f) => sum + f.coveredLines);

  /// Overall coverage percentage (0–100).
  ///
  /// Returns `0` when [totalLines] is zero.
  double get coveragePercent {
    if (totalLines == 0) return 0;
    return (coveredLines / totalLines) * 100;
  }

  /// Whether total coverage is at least [minimumPercent] (0–100).
  ///
  /// Compares line counts instead of [coveragePercent], so floating point
  /// rounding can't fail a report that exactly meets the minimum (29 of 100
  /// lines is 28.999999999999996 as a double). A report with no tracked
  /// lines counts as 0%.
  bool meetsMinimum(double minimumPercent) {
    if (totalLines == 0) return minimumPercent <= 0;
    return coveredLines * 100 >= minimumPercent * totalLines;
  }

  /// Groups [files] by their parent folder path.
  ///
  /// Files in the project root are grouped under `'.'`.
  Map<String, List<FileReport>> get filesByFolder {
    final Map<String, List<FileReport>> grouped = {};

    for (final file in files) {
      final folder = _getFolder(file.path);
      grouped.putIfAbsent(folder, () => []).add(file);
    }

    return grouped;
  }

  /// Builds a hierarchical [FolderNode] tree from all [files].
  ///
  /// The returned root node has the name `'root'`.
  FolderNode get folderTree {
    final root = FolderNode('root', '');

    for (final file in files) {
      final normalizedPath = file.path.replaceAll('\\', '/');
      final parts = normalizedPath.split('/');
      var currentNode = root;

      if (parts.length == 1) {
        root.files.add(file);
        continue;
      }

      for (var i = 0; i < parts.length - 1; i++) {
        final folderName = parts[i];
        final folderPath = parts.sublist(0, i + 1).join('/');

        currentNode = currentNode.getOrCreateChild(folderName, folderPath);
      }

      currentNode.files.add(file);
    }

    return root;
  }

  String _getFolder(String path) {
    final normalizedPath = path.replaceAll('\\', '/');
    final lastSlash = normalizedPath.lastIndexOf('/');
    return lastSlash == -1 ? '.' : normalizedPath.substring(0, lastSlash);
  }
}

/// A node in the hierarchical folder tree used to display coverage
/// grouped by directory.
class FolderNode {
  /// Display name of this folder.
  final String name;

  /// Full path of this folder relative to the project root.
  final String path;

  /// Child folders keyed by their name.
  final Map<String, FolderNode> children = {};

  /// Files that belong directly to this folder.
  final List<FileReport> files = [];

  /// Creates a [FolderNode] with the given [name] and [path].
  FolderNode(this.name, this.path);

  /// Returns the child node for [name], creating one if it doesn't exist.
  FolderNode getOrCreateChild(String name, String path) {
    return children.putIfAbsent(name, () => FolderNode(name, path));
  }

  /// Total tracked lines in this folder and all descendant folders.
  int get totalLines {
    var total = files.fold(0, (sum, f) => sum + f.totalLines);
    for (final child in children.values) {
      total += child.totalLines;
    }
    return total;
  }

  /// Total covered lines in this folder and all descendant folders.
  int get coveredLines {
    var total = files.fold(0, (sum, f) => sum + f.coveredLines);
    for (final child in children.values) {
      total += child.coveredLines;
    }
    return total;
  }

  /// Coverage percentage (0–100) for this folder and its descendants.
  ///
  /// Returns `0` when [totalLines] is zero.
  double get coveragePercent {
    if (totalLines == 0) return 0;
    return (coveredLines / totalLines) * 100;
  }

  /// Whether this folder contains any child folders.
  bool get hasChildren => children.isNotEmpty;

  /// Whether this folder directly contains any files.
  bool get hasFiles => files.isNotEmpty;
}

/// Coverage data for a single source file.
class FileReport {
  /// Path to the source file (as reported by LCOV).
  final String path;

  /// Map of line number → hit count for tracked lines.
  final Map<int, int> lineHits;

  /// Total number of tracked lines in the file.
  final int totalLines;

  /// Number of lines that were executed at least once.
  final int coveredLines;

  /// Creates a [FileReport].
  FileReport({
    required this.path,
    required this.lineHits,
    required this.totalLines,
    required this.coveredLines,
  });

  /// Coverage percentage (0–100) for this file.
  ///
  /// Returns `0` when [totalLines] is zero.
  double get coveragePercent {
    if (totalLines == 0) return 0;
    return (coveredLines / totalLines) * 100;
  }

  /// Extracts the file name (basename) from [path].
  ///
  /// Handles both Unix (`/`) and Windows (`\`) separators.
  String get fileName {
    final normalizedPath = path.replaceAll('\\', '/');
    return normalizedPath.split('/').last;
  }
}
