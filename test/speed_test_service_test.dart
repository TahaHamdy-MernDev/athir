import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hg8145v5_app/core/services/speed_test_service.dart';

void main() {
  group('SpeedTestService math helpers', () {
    test('bytesPerSecToMbps converts accurately and guards invalid inputs', () {
      expect(SpeedTestService.bytesPerSecToMbps(1250000), closeTo(10.0, 0.001));
      expect(SpeedTestService.bytesPerSecToMbps(0), 0);
      expect(SpeedTestService.bytesPerSecToMbps(-50), 0);
      expect(SpeedTestService.bytesPerSecToMbps(double.nan), 0);
      expect(SpeedTestService.bytesPerSecToMbps(double.infinity), 0);
    });

    test('computeMedian handles odd, even, and empty lists', () {
      expect(SpeedTestService.computeMedian([]), 0);
      expect(SpeedTestService.computeMedian([18, 12, 25]), 18);
      expect(SpeedTestService.computeMedian([10, 20, 30, 40]), 25);
    });

    test('computeJitter computes mean absolute difference between probes', () {
      expect(SpeedTestService.computeJitter([]), 0);
      expect(SpeedTestService.computeJitter([15]), 0);
      expect(SpeedTestService.computeJitter([10, 14, 12, 16]), closeTo(3.333, 0.01));
    });
  });

  group('SpeedTestService loopback integration', () {
    late HttpServer server;

    setUp(() async {
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final chunk = Uint8List(64 * 1024);
      server.listen((req) async {
        if (req.uri.path == '/down') {
          final bytes = int.tryParse(req.uri.queryParameters['bytes'] ?? '0') ?? 0;
          req.response.statusCode = HttpStatus.ok;
          var remaining = bytes;
          while (remaining > 0) {
            final n = remaining < chunk.length ? remaining : chunk.length;
            req.response.add(n == chunk.length ? chunk : chunk.sublist(0, n));
            remaining -= n;
          }
          await req.response.close();
        } else if (req.uri.path == '/up') {
          await req.drain<void>();
          req.response.statusCode = HttpStatus.ok;
          req.response.write('ok');
          await req.response.close();
        } else {
          req.response.statusCode = HttpStatus.notFound;
          await req.response.close();
        }
      });
    });

    tearDown(() async {
      await server.close(force: true);
    });

    test('runs ping, download, and upload phases end-to-end', () async {
      final base = 'http://${server.address.address}:${server.port}';
      final service = SpeedTestService(
        downloadBaseUrl: '$base/down',
        uploadUrl: '$base/up',
        downloadBytes: 256 * 1024,
        uploadBytes: 256 * 1024,
        pingProbes: 3,
      );

      final phases = <SpeedTestPhase>[];
      final result = await service.run(
        onUpdate: (snap) {
          if (phases.isEmpty || phases.last != snap.phase) {
            phases.add(snap.phase);
          }
        },
      );

      expect(result.phase, SpeedTestPhase.done);
      expect(result.pingMs, isNotNull);
      expect(result.pingMs!, greaterThanOrEqualTo(0));
      expect(result.downloadMbps, greaterThan(0));
      expect(result.uploadMbps, greaterThan(0));
      expect(result.bytesUsed, greaterThanOrEqualTo(512 * 1024));
      expect(phases, containsAllInOrder([
        SpeedTestPhase.ping,
        SpeedTestPhase.download,
        SpeedTestPhase.upload,
        SpeedTestPhase.done,
      ]));
    });

    test('respects cancellation token immediately', () async {
      final base = 'http://${server.address.address}:${server.port}';
      final service = SpeedTestService(
        downloadBaseUrl: '$base/down',
        uploadUrl: '$base/up',
        downloadBytes: 256 * 1024,
        uploadBytes: 256 * 1024,
        pingProbes: 3,
      );
      final token = SpeedTestCancelToken()..cancel();

      final result = await service.run(
        onUpdate: (_) {},
        cancelToken: token,
      );

      expect(result.phase, SpeedTestPhase.cancelled);
    });
  });
}
