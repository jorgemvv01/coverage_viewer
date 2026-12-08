import 'package:coverage_viewer/src/models/coverage_report.dart';

/// Parses LCOV tracefiles.
///
/// Records with the same `SF:` path (common when tracefiles are
/// concatenated, e.g. one per test shard) are merged into one [FileReport]:
/// hits are summed per line, like `lcov -a` does.
class LcovParser {
  CoverageReport parse(String content) {
    final files = <String, FileReport>{};
    final lines = content.split('\n');

    String? currentFile;
    Map<int, int> currentHits = {};
    int linesFound = 0;
    int linesHit = 0;

    for (final line in lines) {
      final trimmedLine = line.trim();

      if (trimmedLine.startsWith('SF:')) {
        currentFile = trimmedLine.substring(3).trim();
        currentHits = {};
        linesFound = 0;
        linesHit = 0;
      } else if (trimmedLine.startsWith('DA:')) {
        final parts = trimmedLine.substring(3).split(',');
        if (parts.length >= 2) {
          final lineNum = int.tryParse(parts[0]);
          final hits = int.tryParse(parts[1]);
          if (lineNum != null && hits != null) {
            currentHits[lineNum] = hits;
          }
        }
      } else if (trimmedLine.startsWith('LF:')) {
        linesFound = int.tryParse(trimmedLine.substring(3)) ?? 0;
      } else if (trimmedLine.startsWith('LH:')) {
        linesHit = int.tryParse(trimmedLine.substring(3)) ?? 0;
      } else if (trimmedLine == 'end_of_record' && currentFile != null) {
        final record = FileReport(
          path: currentFile,
          lineHits: Map.from(currentHits),
          totalLines: linesFound,
          coveredLines: linesHit,
        );
        final previous = files[currentFile];
        files[currentFile] =
            previous == null ? record : _merge(previous, record);
        currentFile = null;
      }
    }

    return CoverageReport(files.values.toList());
  }

  FileReport _merge(FileReport a, FileReport b) {
    final hits = Map<int, int>.from(a.lineHits);
    b.lineHits.forEach((line, count) {
      hits[line] = (hits[line] ?? 0) + count;
    });

    if (hits.isEmpty) {
      // No DA lines to merge: keep the larger summary counts.
      return FileReport(
        path: a.path,
        lineHits: hits,
        totalLines: a.totalLines > b.totalLines ? a.totalLines : b.totalLines,
        coveredLines:
            a.coveredLines > b.coveredLines ? a.coveredLines : b.coveredLines,
      );
    }
    return FileReport(
      path: a.path,
      lineHits: hits,
      totalLines: hits.length,
      coveredLines: hits.values.where((count) => count > 0).length,
    );
  }
}
