import 'package:flutter_test/flutter_test.dart';
import 'package:hg8145v5_app/router/router_models.dart';
import 'package:hg8145v5_app/router/wlan_payload_builder.dart';

void main() {
  const band24 = WifiBandConfig(
    band: WifiBand.band24,
    ssidIndex: 1,
    ssid: 'HomeNet',
    enabled: true,
    maxAssociatedDevices: 5,
    authMode: '11i',
    encryptMode: 'AESEncryption',
    isolation: false,
    broadcastEnabled: true,
    wmmEnabled: true,
    standard: '11bgn',
  );

  const band5 = WifiBandConfig(
    band: WifiBand.band5,
    ssidIndex: 5,
    ssid: 'HomeNet',
    enabled: true,
    maxAssociatedDevices: 5,
    authMode: '11i',
    encryptMode: 'AESEncryption',
    isolation: false,
    broadcastEnabled: true,
    wmmEnabled: false,
    standard: '11ac',
  );

  test('2.4GHz SSID-only update uses %20 spaces, omits k.PreSharedKey, unchanged WMMEnable and AssociateNum', () {
    final req = buildWlanSetRequest(
      band: WifiBand.band24,
      current: band24,
      patch: const WifiPatch(ssid: 'New Home'),
    );

    expect(
      req.path,
      '/html/amp/wlanbasic/set.cgi'
      '?c1=InternetGatewayDevice.X_HW_DEBUG.WLANConfigAction'
      '&w=InternetGatewayDevice.X_HW_DEBUG.AMP.WifiCoverSetWlanBasic'
      '&y=InternetGatewayDevice.LANDevice.1.WLANConfiguration.1'
      '&c2=InternetGatewayDevice.X_HW_DEBUG.WLANConfigAction'
      '&RequestFile=html/amp/wlanbasic/WlanBasic.asp',
    );
    expect(req.refererPath, '/html/amp/wlanbasic/WlanBasic.asp?2G');

    final keys = req.fields.map((e) => e.key).toList();
    expect(keys, isNot(contains('k.PreSharedKey')));
    expect(keys, isNot(contains('y.WMMEnable')));
    expect(keys, isNot(contains('y.X_HW_AssociateNum')));
    expect(keys.indexOf('y.Enable'), 0);
    expect(keys.indexOf('y.SSID'), lessThan(keys.indexOf('w.SsidInst')));
    expect(keys.last, 'c2.SSIDList');

    final encoded = req.encodeBody('TOK123');
    expect(encoded, endsWith('&x.X_HW_Token=TOK123'));
    expect(encoded, contains('y.SSID=New%20Home'));
    expect(encoded, isNot(contains('New+Home')));
    expect(encoded, contains('w.Standard=11bgn'));
    expect(encoded, contains('w.WMMEnable=1'));
    expect(encoded, contains('c1.ActionType=0'));
    expect(encoded, contains('c2.ActionType=1'));
    expect(encoded, contains('c2.SSIDList=1'));
  });

  test('5GHz password + maxDevices update includes k domain and y.X_HW_AssociateNum', () {
    final req = buildWlanSetRequest(
      band: WifiBand.band5,
      current: band5,
      patch: const WifiPatch(
        ssid: 'NewHome5',
        wpaKey: 'StrongPass123',
        maxAssociatedDevices: 10,
      ),
    );

    expect(req.path, contains('y=InternetGatewayDevice.LANDevice.1.WLANConfiguration.5'));
    expect(
      req.path,
      contains('k=InternetGatewayDevice.LANDevice.1.WLANConfiguration.5.PreSharedKey.1'),
    );
    expect(req.refererPath, '/html/amp/wlanbasic/WlanBasic.asp?5G');

    final encoded = req.encodeBody('TOK5');
    expect(encoded, contains('y.X_HW_AssociateNum=10'));
    expect(encoded, contains('k.PreSharedKey=StrongPass123'));
    expect(encoded, contains('w.SsidInst=5'));
    expect(encoded, contains('w.Standard=11ac'));
    expect(encoded, contains('w.WMMEnable=0'));
    expect(encoded, contains('c2.SSIDList=5'));
    expect(encoded, endsWith('&x.X_HW_Token=TOK5'));
  });

  test('emits y.WMMEnable only when explicitly changed', () {
    final req = buildWlanSetRequest(
      band: WifiBand.band24,
      current: band24,
      patch: const WifiPatch(ssid: 'HomeNet'),
      wmmOverride: false,
    );
    final keys = req.fields.map((e) => e.key).toList();
    expect(keys, contains('y.WMMEnable'));
    expect(req.encodeBody('T'), contains('y.WMMEnable=0'));
  });

  test('simplewificfg dual-band atomic request updates both 2.4G and 5G in one POST', () {
    final req = buildDualBandSimpleWifiRequest(
      current24: band24,
      current5: band5,
      ssid24: 'Taha Home',
      ssid5: 'Taha Home',
      broadcastEnabled: false,
      enable24: true,
      enable5: false,
      wpaKey: 'NewPass2026',
    );

    expect(
      req.path,
      '/html/amp/wlanbasic/set.cgi'
      '?m=InternetGatewayDevice.X_HW_DEBUG.AMP.WifiCoverSetWlanBasic'
      '&psk0=InternetGatewayDevice.LANDevice.1.WLANConfiguration.1.PreSharedKey.1'
      '&w0=InternetGatewayDevice.LANDevice.1.WLANConfiguration.1'
      '&psk1=InternetGatewayDevice.LANDevice.1.WLANConfiguration.5.PreSharedKey.1'
      '&w1=InternetGatewayDevice.LANDevice.1.WLANConfiguration.5'
      '&r3=InternetGatewayDevice.X_HW_DEBUG.AMP.SetDualWifiCoverEnable'
      '&r2=InternetGatewayDevice.LANDevice.1.WiFi.Radio.2'
      '&RequestFile=html/amp/wlanbasic/simplewificfg.asp',
    );
    expect(req.refererPath, '/html/amp/wlanbasic/simplewificfg.asp');

    final encoded = req.encodeBody('TOK_DUAL');
    expect(encoded, contains('psk0.PreSharedKey=NewPass2026'));
    expect(encoded, contains('m.Key=NewPass2026'));
    expect(encoded, contains('w0.SSID=Taha%20Home'));
    expect(encoded, contains('w0.SSIDAdvertisementEnabled=0'));
    expect(encoded, contains('m.SsidInst=1'));
    expect(encoded, contains('psk1.PreSharedKey=NewPass2026'));
    expect(encoded, contains('m.Key5G=NewPass2026'));
    expect(encoded, contains('w1.SSID=Taha%20Home'));
    expect(encoded, contains('m.SsidInst5G=5'));
    expect(encoded, contains('r3.RadioInst=2'));
    expect(encoded, contains('r3.FirstBandEnable=0'));
    expect(encoded, contains('r2.Enable=0'));
    expect(encoded, endsWith('&x.X_HW_Token=TOK_DUAL'));
  });

  test('simplewificfg dual-band omits psk and radio params when unchanged', () {
    final req = buildDualBandSimpleWifiRequest(
      current24: band24,
      current5: band5,
      ssid24: 'UnifiedNet',
      ssid5: 'UnifiedNet',
      broadcastEnabled: true,
      enable24: true,
      enable5: true,
    );

    expect(req.path, isNot(contains('psk0=')));
    expect(req.path, isNot(contains('psk1=')));
    expect(req.path, isNot(contains('r3=')));
    expect(req.path, isNot(contains('r1=')));
    expect(req.path, isNot(contains('r2=')));
    expect(req.encodeBody('T'), isNot(contains('PreSharedKey')));
  });

  test('WlanAdvance 2.4G bandwidth saver builds exact ordered form payload', () {
    final eco = buildWlanAdvance2gSaverRequest(
      standard: '11b',
      transmitPower: 60,
    );
    expect(
      eco.path,
      '/html/amp/wlanadv/set.cgi?y=InternetGatewayDevice.LANDevice.1.WLANConfiguration.1&RequestFile=html/amp/wlanadv/WlanAdvance.asp',
    );
    expect(eco.refererPath, '/html/amp/wlanadv/WlanAdvance.asp?2G');
    expect(
      eco.encodeBody('TOK_ADV'),
      'y.X_HW_HT20=1&y.TransmitPower=60&y.X_HW_Standard=11b&x.X_HW_Token=TOK_ADV',
    );

    final full = buildWlanAdvance2gSaverRequest(
      standard: '11bgn',
      transmitPower: 100,
    );
    expect(
      full.encodeBody('TOK_FULL'),
      'y.X_HW_HT20=0&y.TransmitPower=100&y.X_HW_Standard=11bgn&x.X_HW_Token=TOK_FULL',
    );
  });
}
