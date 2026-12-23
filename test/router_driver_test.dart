import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hg8145v5_app/core/services/error_report_service.dart';
import 'package:hg8145v5_app/router/router_driver.dart';
import 'package:hg8145v5_app/router/router_models.dart';

void main() {
  group('RouterDriver profile auto-detection', () {
    test('detects HG8145V5 as stable', () {
      final p = resolveRouterProfile('Huawei HG8145V5');
      expect(p.id, 'hg8145v5');
      expect(p.tier, RouterSupportTier.stable);
      expect(p.isStable, isTrue);
    });

    test('detects EG8145V5, HG8145X6, and HG8245W5 as experimental', () {
      final eg = resolveRouterProfile('EG8145V5');
      expect(eg.id, 'eg8145v5');
      expect(eg.isExperimental, isTrue);

      final x6 = resolveRouterProfile('OptiXstar HG8145X6');
      expect(x6.id, 'hg8145x6');
      expect(x6.isExperimental, isTrue);
      expect(x6.supportsWifi6, isTrue);

      final w5 = resolveRouterProfile('EchoLife HG8245W5');
      expect(w5.id, 'hg8245w5');
      expect(w5.isExperimental, isTrue);
    });

    test('falls back to generic experimental Huawei ONT for unknown models', () {
      final other = resolveRouterProfile('HS8545M5');
      expect(other.id, 'huawei_ont_generic');
      expect(other.isExperimental, isTrue);
      expect(other.displayName, 'HS8545M5');
    });

    test('recognizes WPA3 / SAE encryption as strong for Wi-Fi 6 routers', () {
      const band = WifiBandConfig(
        band: WifiBand.band5,
        ssidIndex: 5,
        ssid: 'Athir_6',
        enabled: true,
        maxAssociatedDevices: 16,
        authMode: 'WPA3-SAE',
        encryptMode: 'AESEncryption',
        isolation: false,
      );
      expect(band.isStrongEncryption, isTrue);
    });
  });

  group('ErrorReportService Cloudflare Worker submission', () {
    test('sends sanitized payload with X-Athir-Key and parses issueNumber', () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));

      String? seenKey;
      Map<String, dynamic>? seenBody;

      server.listen((req) async {
        seenKey = req.headers.value('x-athir-key');
        final raw = await utf8.decoder.bind(req).join();
        seenBody = jsonDecode(raw) as Map<String, dynamic>;
        req.response
          ..statusCode = HttpStatus.ok
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({'ok': true, 'issueNumber': 42}));
        await req.response.close();
      });

      final res = await ErrorReportService.submitToGitHubWorker(
        title: '[Beta] HG8145X6 PassWord=Secret123',
        body: 'Cookie=abc123\nEndpoint=/html/ssmp/sntp/sntp.asp',
        kind: 'beta-router',
        endpointUrl: 'http://${server.address.address}:${server.port}/report',
        appKey: 'test_key',
      );

      expect(res.ok, isTrue);
      expect(res.issueNumber, 42);
      expect(seenKey, 'test_key');
      expect(seenBody?['title'], isNot(contains('Secret123')));
      expect(seenBody?['body'], isNot(contains('abc123')));
      expect(seenBody?['kind'], 'beta-router');
    });
  });
}
