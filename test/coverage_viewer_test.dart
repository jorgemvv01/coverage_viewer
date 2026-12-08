import 'dart:io';

import 'package:coverage_viewer/coverage_viewer.dart';
import 'package:coverage_viewer/src/coverage_viewer.dart' show isAddressInUse;
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

void main() {
  final viewer = CoverageViewer();
  final report = CoverageReport([
    FileReport(
      path: 'lib/src/a b.dart',
      lineHits: {1: 1},
      totalLines: 1,
      coveredLines: 1,
    ),
  ]);

  group('buildHandler', () {
    final handler = viewer.buildHandler(report);

    Future<Response> get(String path) async =>
        await handler(Request('GET', Uri.parse('http://localhost$path')));

    test('serves the index', () async {
      final response = await get('/');
      expect(response.statusCode, 200);
      expect(response.headers['content-type'], startsWith('text/html'));
      expect(await response.readAsString(), contains('Coverage report'));
    });

    test('serves a file detail page for a known (encoded) path', () async {
      final encoded = Uri.encodeComponent('lib/src/a b.dart');
      final response = await get('/file/$encoded');
      expect(response.statusCode, 200);
      expect(await response.readAsString(), contains('a b.dart'));
    });

    test('returns 404 for a path not in the report', () async {
      final response = await get('/file/lib%2Fnope.dart');
      expect(response.statusCode, 404);
    });
  });

  group('startServer', () {
    test('uses the requested port when it is free', () async {
      final probe = await ServerSocket.bind('localhost', 0);
      final freePort = probe.port;
      await probe.close();

      final server = await viewer.startServer(report, freePort,
          openBrowser: false, logRequests: false);
      addTearDown(() => server.close(force: true));

      expect(server.port, freePort);
    });

    test('falls back to another port when the requested one is busy', () async {
      final blocker = await ServerSocket.bind('localhost', 0);
      addTearDown(blocker.close);

      final server = await viewer.startServer(report, blocker.port,
          openBrowser: false, logRequests: false);
      addTearDown(() => server.close(force: true));

      expect(server.port, isNot(blocker.port));
      final client = HttpClient();
      addTearDown(client.close);
      final response = await (await client
              .getUrl(Uri.parse('http://localhost:${server.port}/')))
          .close();
      expect(response.statusCode, 200);
    });

    test('picks a free port when 0 is given', () async {
      final server = await viewer.startServer(report, 0,
          openBrowser: false, logRequests: false);
      addTearDown(() => server.close(force: true));

      expect(server.port, greaterThan(0));
    });
  });

  group('isAddressInUse', () {
    test('recognizes address-in-use codes on every OS', () {
      for (final code in [98, 48, 10048]) {
        expect(
            isAddressInUse(SocketException('bind', osError: OSError('', code))),
            isTrue,
            reason: '$code');
      }
    });

    test('does not treat permission errors as a busy port', () {
      // EACCES on Linux/macOS.
      expect(isAddressInUse(SocketException('bind', osError: OSError('', 13))),
          isFalse);
    });

    test('falls back to the message when there is no OS error', () {
      expect(isAddressInUse(const SocketException('Address already in use')),
          isTrue);
      expect(
          isAddressInUse(const SocketException('Permission denied')), isFalse);
    });

    test('a real busy port produces an address-in-use error', () async {
      final blocker = await ServerSocket.bind('localhost', 0);
      addTearDown(blocker.close);
      try {
        final second = await ServerSocket.bind('localhost', blocker.port);
        await second.close();
        markTestSkipped('This OS allowed binding the same port twice.');
      } on SocketException catch (e) {
        expect(isAddressInUse(e), isTrue, reason: '$e');
      }
    });
  });
}
