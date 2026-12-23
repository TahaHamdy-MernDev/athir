import 'package:flutter_test/flutter_test.dart';
import 'package:hg8145v5_app/router/router_audit.dart';
import 'package:hg8145v5_app/router/router_models.dart';
import 'package:hg8145v5_app/router/router_parsers.dart';

void main() {
  group('Huawei HG8145V5 token & escape helpers', () {
    test('strips UTF-8 BOM and whitespace from rand token', () {
      expect(cleanHuaweiToken('\uFEFF392a96b1c0b7f4a2\r\n'), '392a96b1c0b7f4a2');
    });

    test('decodes Huawei hex escape sequences', () {
      expect(decodeHuaweiEscapes(r'My\x20WiFi\x2e5G'), 'My WiFi.5G');
    });

    test('extracts hwonttoken hidden CSRF input from .asp HTML', () {
      const html =
          '<input type="hidden" name="onttoken" id="hwonttoken" value="a1b2c3d4e5f60718293a4b5c6d7e8f90">';
      expect(extractOntToken(html), 'a1b2c3d4e5f60718293a4b5c6d7e8f90');
    });
  });

  group('Huawei HG8145V5 HTML/JS parsers', () {
    test('parses optical health metrics (both 6-arg and TEDATA2 LinkStatus formats)', () {
      const html = '''
        <script>
          var opticInfos = new Array(new stOpticInfo("InternetGatewayDevice.X_HW_DEBUG.AMP.Optic","ok","2\\x2e19\\x20","\\x2d18\\x2e60","3300","32","7"));
        </script>
      ''';
      final health = parseOpticalHealth(html);
      expect(health.ontStatus, 'O5 (OK)');
      expect(health.txPowerDbm, 2.19);
      expect(health.rxPowerDbm, -18.60);
      expect(health.temperatureC, 32);
      expect(health.isRxHealthy, isTrue);
      expect(health.isTxHealthy, isTrue);
    });

    test('parses TEDATA2 FltsecLevelx and stTimeInfo accurately', () {
      const fwHtml = '''
        var FltsecLevelx = 'Medium';
        var FltsecLevel = changechar(FltsecLevelx);
      ''';
      const sntpHtml = '''
        var TimeInfos = new Array(new stTimeInfo("InternetGatewayDevice.Time","1","clock\\x2efmt\\x2ehe\\x2enet","clock\\x2enyc\\x2ehe\\x2enet","","","Cairo","86400"));
      ''';
      final sec = parseSecurityAndTime(firewallHtml: fwHtml, sntpHtml: sntpHtml);
      expect(sec.firewallLevel, 'Medium');
      expect(sec.isFirewallOptimal, isTrue);
      expect(sec.ntpEnabled, isTrue);
      expect(sec.timeZone, 'Cairo');
      expect(sec.isTimeSynced, isTrue);
    });

    test('parses 2.4G and 5G WLAN configs', () {
      const html = '''
        <script>
          var WlanList = new Array(
            new stWlanBasic("InternetGatewayDevice.LANDevice.1.WLANConfiguration.1", "1", "WE_2.4G", "11i", "WPA2-PSK", "Secret123#", "AES", "16", "0"),
            new stWlanBasic("InternetGatewayDevice.LANDevice.1.WLANConfiguration.5", "1", "WE_5G", "WPAand11i", "WPA/WPA2", "Secret123#", "TKIPandAES", "5", "1")
          );
        </script>
      ''';
      final wlan = parseWlanConfig(html);
      expect(wlan.band24.ssid, 'WE_2.4G');
      expect(wlan.band24.isStrongEncryption, isTrue);
      expect(wlan.band24.isolation, isFalse);
      expect(wlan.band24.maxAssociatedDevices, 16);

      expect(wlan.band5.ssid, 'WE_5G');
      expect(wlan.band5.isStrongEncryption, isFalse);
      expect(wlan.band5.isolation, isTrue);
      expect(wlan.band5.maxAssociatedDevices, 5);
    });

    test('parses connected devices and detects randomized MACs', () {
      const html = '''
        <script>
          var UserDevList = new Array(
            new stUserDev("1", "00:11:22:33:44:55", "192.168.100.11", "0", "LAN1", "Online", "Workstation"),
            new stUserDev("2", "DA:A1:19:62:3B:11", "192.168.100.22", "1", "SSID1", "Online", "--"),
            new stUserDev("3", "F4:F5:DB:8C:7A:99", "192.168.100.33", "1", "SSID5", "Online", "iPhone-15")
          );
        </script>
      ''';
      final devices = parseDeviceList(html);
      expect(devices.length, 3);
      expect(devices[0].connectionType, DeviceConnectionType.wired);
      expect(devices[1].connectionType, DeviceConnectionType.wifi24);
      expect(devices[1].isRandomizedMac, isTrue);
      expect(devices[2].connectionType, DeviceConnectionType.wifi5);
      expect(devices[2].displayName, 'iPhone-15');
    });

    test('parses MAC filter blacklist entries', () {
      const html = '''
        <script>
          var FilterMode = "1";
          var FilterList = new Array(
            new stFilter("AA:BB:CC:DD:EE:FF"),
            new stFilter("11:22:33:44:55:66")
          );
        </script>
      ''';
      final cfg = parseMacFilter(html);
      expect(cfg.mode, MacFilterMode.blacklist);
      expect(cfg.entries, ['AA:BB:CC:DD:EE:FF', '11:22:33:44:55:66']);
    });

    test('builds audit checklist flagging suboptimal router settings', () {
      final snapshot = RouterSnapshot(
        fetchedAt: DateTime(2026, 12, 17),
        optical: const OpticalHealth(ontStatus: 'O5', rxPowerDbm: -18.7, txPowerDbm: 2.1),
        vitals: const DeviceVitals(model: 'HG8145V5'),
        band24: const WifiBandConfig(
          band: WifiBand.band24,
          ssidIndex: 1,
          ssid: 'WE_2.4',
          enabled: true,
          maxAssociatedDevices: 16,
          authMode: 'WPAand11i',
          encryptMode: 'TKIPandAES',
          isolation: true,
        ),
        band5: const WifiBandConfig(
          band: WifiBand.band5,
          ssidIndex: 5,
          ssid: 'WE_5',
          enabled: true,
          maxAssociatedDevices: 16,
          authMode: '11i',
          encryptMode: 'AES',
          isolation: false,
          autoChannelWithoutDfs: false,
        ),
        security: const SystemSecurityState(
          firewallLevel: 'User-defined',
          ntpEnabled: false,
          currentTime: '1981-01-03',
        ),
        devices: const [],
        macFilter: const MacFilterConfig(mode: MacFilterMode.blacklist, entries: []),
      );

      final items = buildRouterAudit(snapshot);
      expect(items.length, 4);
      expect(items.every((i) => !i.passed), isTrue);
    });

    test('parses live HG8145V5 stDeviceInfo and dev_uptime seconds', () {
      const html = '''
        var deviceInfos = new Array(new stDeviceInfo("InternetGatewayDevice.DeviceInfo","4857544300000000","26AD\\x2eA","V5R022C10S445","HG8145V5","HWTC"));
        var cpuUsed = '19%';
        var memUsed = '50%';
        var dev_uptime = '743';
      ''';
      final v = parseDeviceVitals(html);
      expect(v.model, 'HG8145V5');
      expect(v.hardwareVersion, '26AD.A');
      expect(v.softwareVersion, 'V5R022C10S445');
      expect(v.cpuPercent, 19);
      expect(v.memoryPercent, 50);
      expect(v.uptimeText, '12m');
    });

    test('parses live HG8145V5 stMacFilter and extracts del.cgi domains', () {
      const html = '''
        var enableFilter = '1';
        var Mode = '0';
        var MacFilter = new Array(
          new stMacFilter("InternetGatewayDevice.X_HW_Security.WLANMacFilter.1","SSID1","Phone","AA:BB:CC:DD:EE:FF"),
          new stMacFilter("InternetGatewayDevice.X_HW_Security.WLANMacFilter.2","SSID5","Phone","AA:BB:CC:DD:EE:FF")
        );
      ''';
      final cfg = parseMacFilter(html);
      expect(cfg.mode, MacFilterMode.blacklist);
      expect(cfg.entries, ['AA:BB:CC:DD:EE:FF']);
      expect(extractMacFilterDomains(html, 'aa:bb:cc:dd:ee:ff'), [
        'InternetGatewayDevice.X_HW_Security.WLANMacFilter.1',
        'InternetGatewayDevice.X_HW_Security.WLANMacFilter.2',
      ]);
    });

    test('parses live HG8145V5 waninfo.asp PPPWANStatistics counters', () {
      const html = '''
        var IPWANStatistics = new Array(
          new WANStats("InternetGatewayDevice.WANDevice.1.WANConnectionDevice.4.WANIPConnection.1.Stats","169","141379","0","0","15","4478","0","0"),
          null
        );
        var PPPWANStatistics = new Array(
          new WANStats("InternetGatewayDevice.WANDevice.1.WANConnectionDevice.1.WANPPPConnection.1.Stats","175985","89751478","0","0","312261","341641687","0","0"),
          null
        );
      ''';
      final stats = parseWanTrafficStats(html);
      expect(stats, isNotNull);
      expect(stats!.txPackets, 175985);
      expect(stats.txBytes, 89751478);
      expect(stats.rxPackets, 312261);
      expect(stats.rxBytes, 341641687);
    });

    test('parses live HG8145V5 getassociateddeviceinfo.asp STA link & RSSI stats', () {
      const js = r'''
        function() {
          return new Array(
            new stAssociatedDevice("InternetGatewayDevice\x2eLANDevice\x2e1\x2eWLANConfiguration\x2e1\x2eAssociatedDevice\x2e1","76\x3aB7\x3a6D\x3a17\x3aD7\x3a35","3559","65","72","\x2d68","\x2d92","24","26","11bgn","4294967295","1","0","192\x2e168\x2e100\x2e32","Galaxy\x2dTab\x2dA11","1\x2a1","1","1","1","0","0"),
            null
          );
        }
      ''';
      final map = parseAssociatedDeviceStats(js);
      expect(map.length, 1);
      final sta = map['76:B7:6D:17:D7:35'];
      expect(sta, isNotNull);
      expect(sta!.uptimeSeconds, 3559);
      expect(sta.rxRateMbps, 65);
      expect(sta.txRateMbps, 72);
      expect(sta.rssiDbm, -68);
      expect(sta.snrDb, 24);
      expect(sta.workingMode, '11bgn');
    });

    test('parses 2.4GHz standard and transmitPower from wlanadvance_com_api.asp', () {
      const html = r'''
        var wlanArr = new Array(
          new stWlanWifi("InternetGatewayDevice.LANDevice.1.WLANConfiguration.1","ath0","1","Taha","1","11b","2","60","EG","1","1"),
          null
        );
      ''';
      final res = parse2gAdvanceSettings(html);
      expect(res.standard, '11b');
      expect(res.transmitPower, 60);
    });
  });
}
