import 'package:flutter_test/flutter_test.dart';
import 'package:hg8145v5_app/router/wlan_payload_builder.dart';

void main() {
  test('MAC filter add request uses hyphenated SSID-1 and SSID-5 (not SSID1/SSID5)', () {
    final req24 = buildMacFilterAddRequest(
      mac: '02:00:00:00:00:a1',
      ssidIndex: 1,
    );
    expect(
      req24.path,
      '/html/bbsp/wlanmacfilter/add.cgi?x=InternetGatewayDevice.X_HW_Security.WLANMacFilter&RequestFile=html/bbsp/wlanmacfilter/wlanmacfilter.asp',
    );
    expect(
      req24.encodeBody('TOK1'),
      'x.SourceMACAddress=02%3A00%3A00%3A00%3A00%3AA1'
      '&x.SSIDName=SSID-1'
      '&x.DeviceName='
      '&x.Enable=1'
      '&x.X_HW_Token=TOK1',
    );

    final req5 = buildMacFilterAddRequest(
      mac: '02:00:00:00:00:a1',
      ssidIndex: 5,
    );
    expect(req5.encodeBody('TOK5'), contains('x.SSIDName=SSID-5'));
    expect(req5.encodeBody('TOK5'), endsWith('&x.X_HW_Token=TOK5'));
  });
}
