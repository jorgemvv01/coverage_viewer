import 'dart:io';
import 'package:shelf/shelf.dart' hide logRequests;
import 'package:shelf/shelf.dart' as shelf show logRequests;
import 'package:shelf/shelf_io.dart' as io;
import 'package:shelf_router/shelf_router.dart';
import 'package:coverage_viewer/src/models/coverage_report.dart';
import 'package:coverage_viewer/src/models/coverage_thresholds.dart';
import 'package:coverage_viewer/src/parser/lcov_parser.dart';
import 'package:coverage_viewer/src/export/static_exporter.dart';
import 'package:coverage_viewer/src/generator/html_generator.dart';

/// Main entry point for the coverage viewer.
///
/// Provides methods to parse LCOV content and serve an interactive
/// HTML coverage report via a local web server.
class CoverageViewer {
  /// How many consecutive ports are tried after the requested one is busy,
  /// before falling back to a random free port.
  static const int portRetries = 10;

  /// Parses LCOV-formatted [content] and returns a [CoverageReport].
  CoverageReport parseLcov(String content) {
    return LcovParser().parse(content);
  }

  /// Writes [report] as static HTML to [outputDir] and returns its
  /// `index.html`.
  ///
  /// The pages link to each other with relative URLs, so the report works
  /// when opened from disk, uploaded as a CI artifact or served by GitHub
  /// Pages. [outputDir] must be new, empty or a previous export; otherwise a
  /// [FileSystemException] is thrown and nothing is written.
  Future<File> exportHtml(
    CoverageReport report,
    String outputDir, {
    CoverageThresholds? thresholds,
    String? sourceRoot,
  }) {
    return StaticExporter(thresholds: thresholds, sourceRoot: sourceRoot)
        .export(report, outputDir);
  }

  /// Builds the shelf [Handler] that serves the HTML report.
  ///
  /// Useful to embed the viewer in your own server or to test it without
  /// opening a socket.
  /// Source files are looked up relative to [sourceRoot] (defaults to the
  /// current directory).
  Handler buildHandler(
    CoverageReport report, {
    CoverageThresholds? thresholds,
    String? sourceRoot,
  }) {
    final router = Router();
    final htmlGenerator =
        HtmlGenerator(thresholds: thresholds, sourceRoot: sourceRoot);
    final filesByPath = {for (final f in report.files) f.path: f};

    router.get('/', (Request request) {
      final html = htmlGenerator.generateIndex(report);
      return Response.ok(html, headers: {'Content-Type': 'text/html'});
    });

    router.get('/file/<path|.*>', (Request request, String path) {
      final decodedPath = Uri.decodeComponent(path);
      final file = filesByPath[decodedPath];
      if (file == null) {
        return Response.notFound('File not found: $decodedPath');
      }
      final html = htmlGenerator.generateFileDetail(file, report);
      return Response.ok(html, headers: {'Content-Type': 'text/html'});
    });

    return router.call;
  }

  /// Starts a local web server on [port] serving an interactive HTML view
  /// of the given [report].
  ///
  /// If [port] is already in use, the next [portRetries] ports are tried and
  /// then any free port. Pass `0` to always pick a free port. Read the port
  /// actually used from the returned server's [HttpServer.port].
  ///
  /// Optionally accepts custom [thresholds] for coverage color coding, and a
  /// [sourceRoot] to resolve source files against (see [buildHandler]).
  /// Opens the report in the default browser unless [openBrowser] is false.
  ///
  /// Returns the [HttpServer] instance for lifecycle management.
  Future<HttpServer> startServer(
    CoverageReport report,
    int port, {
    CoverageThresholds? thresholds,
    String? sourceRoot,
    bool openBrowser = true,
    bool logRequests = true,
  }) async {
    var pipeline = const Pipeline();
    if (logRequests) {
      pipeline = pipeline.addMiddleware(shelf.logRequests());
    }
    final handler = pipeline.addHandler(buildHandler(
      report,
      thresholds: thresholds,
      sourceRoot: sourceRoot,
    ));

    final server = await _serveOnFreePort(handler, port);

    if (openBrowser) {
      await _openBrowser('http://localhost:${server.port}');
    }

    return server;
  }

  Future<HttpServer> _serveOnFreePort(Handler handler, int port) async {
    if (port != 0) {
      for (var candidate = port; candidate <= port + portRetries; candidate++) {
        if (candidate > 65535) break;
        try {
          return await io.serve(handler, 'localhost', candidate);
        } on SocketException catch (e) {
          // Only a busy port is worth retrying; permission errors and the
          // like are reported as they are.
          if (!isAddressInUse(e)) rethrow;
        }
      }
    }
    return io.serve(handler, 'localhost', 0);
  }

  Future<void> _openBrowser(String url) async {
    try {
      if (Platform.isWindows) {
        await Process.run('cmd', ['/c', 'start', url]);
      } else if (Platform.isMacOS) {
        await Process.run('open', [url]);
      } else if (Platform.isLinux) {
        await Process.run('xdg-open', [url]);
      }
    } catch (e) {
      print('Could not open browser automatically: $e');
    }
  }
}

/// Error codes for "address already in use" on Linux (98), macOS (48) and
/// Windows (10048, WSAEADDRINUSE).
const _addressInUseCodes = {98, 48, 10048};

/// Whether [error] means the port is already taken.
///
/// Also covers the Dart VM's own error when the port is already bound by the
/// same process ("The shared flag to bind() needs to be `true`..."), which
/// carries no OS error code.
bool isAddressInUse(SocketException error) {
  final text = '${error.message} ${error.osError?.message ?? ''}'.toLowerCase();
  if (text.contains('address already in use') || text.contains('shared flag')) {
    return true;
  }
  return _addressInUseCodes.contains(error.osError?.errorCode);
}
