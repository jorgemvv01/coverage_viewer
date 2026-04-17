import 'dart:io';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as io;
import 'package:shelf_router/shelf_router.dart';
import 'package:coverage_viewer/src/models/coverage_report.dart';
import 'package:coverage_viewer/src/models/coverage_thresholds.dart';
import 'package:coverage_viewer/src/parser/lcov_parser.dart';
import 'package:coverage_viewer/src/generator/html_generator.dart';

/// Main entry point for the coverage viewer.
///
/// Provides methods to parse LCOV content and serve an interactive
/// HTML coverage report via a local web server.
class CoverageViewer {
  /// Parses LCOV-formatted [content] and returns a [CoverageReport].
  CoverageReport parseLcov(String content) {
    return LcovParser().parse(content);
  }

  /// Starts a local web server on [port] serving an interactive HTML view
  /// of the given [report].
  ///
  /// Optionally accepts custom [thresholds] for coverage color coding.
  /// Automatically opens the report in the default browser.
  ///
  /// Returns the [HttpServer] instance for lifecycle management.
  Future<HttpServer> startServer(
    CoverageReport report,
    int port, {
    CoverageThresholds? thresholds,
  }) async {
    final router = Router();
    final htmlGenerator = HtmlGenerator(thresholds: thresholds);

    router.get('/', (Request request) {
      final html = htmlGenerator.generateIndex(report);
      return Response.ok(html, headers: {'Content-Type': 'text/html'});
    });

    router.get('/file/<path|.*>', (Request request, String path) {
      final decodedPath = Uri.decodeComponent(path);

      try {
        final file = report.files.firstWhere(
          (f) => f.path == decodedPath,
        );

        final html = htmlGenerator.generateFileDetail(file, report);
        return Response.ok(html, headers: {'Content-Type': 'text/html'});
      } catch (e) {
        return Response.notFound('File not found: $decodedPath');
      }
    });

    final handler =
        const Pipeline().addMiddleware(logRequests()).addHandler(router.call);

    final server = await io.serve(handler, 'localhost', port);

    try {
      if (Platform.isWindows) {
        await Process.run('cmd', ['/c', 'start', 'http://localhost:$port']);
      } else if (Platform.isMacOS) {
        await Process.run('open', ['http://localhost:$port']);
      } else if (Platform.isLinux) {
        await Process.run('xdg-open', ['http://localhost:$port']);
      }
    } catch (e) {
      print('Could not open browser automatically: $e');
    }

    return server;
  }
}
