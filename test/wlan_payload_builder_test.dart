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
}
